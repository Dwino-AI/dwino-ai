// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/cost_estimator.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart' show kHybridCancelled, kHybridTimeout;
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/credits/credit_markers.dart';
import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/app_log.dart';

/// The outcome of a gateway call.
sealed class AiOutcome {
  const AiOutcome();
}

final class AiSuccess extends AiOutcome {
  final ModelResponse response;
  final String requestId;
  final int maxCostMicro;

  /// Completes when the settlement ran (null when it is queued for later, for example offline).
  final Future<SettlementResult?> settlement;
  const AiSuccess(this.response, {required this.requestId, required this.maxCostMicro, required this.settlement});
}

final class AiFailure extends AiOutcome {
  final AppError error;

  /// Set when the request was refused for lack of credits, for the insufficient-credits message.
  final int? requiredMicro;
  final int? availableMicro;
  const AiFailure(this.error, {this.requiredMicro, this.availableMicro});
}

/// The user declined the estimated cost.
final class AiDeclined extends AiOutcome {
  final int maxCostMicro;
  const AiDeclined(this.maxCostMicro);
}

/// Events of a streamed call.
sealed class AiStreamEvent {
  const AiStreamEvent();
}

final class AiStreamStarted extends AiStreamEvent {
  final String requestId;
  final String modelId;
  final ModelRole servedRole;
  final int maxCostMicro;
  const AiStreamStarted({
    required this.requestId,
    required this.modelId,
    required this.servedRole,
    required this.maxCostMicro,
  });
}

final class AiStreamText extends AiStreamEvent {
  final String text;
  const AiStreamText(this.text);
}

final class AiStreamAudio extends AiStreamEvent {
  final List<int> bytes;
  const AiStreamAudio(this.bytes);
}

/// The stream ended. [error] is set when it broke; [partial] when something had been delivered before.
final class AiStreamDone extends AiStreamEvent {
  final AppError? error;
  final bool partial;
  final Future<SettlementResult?> settlement;
  const AiStreamDone({this.error, this.partial = false, required this.settlement});
}

/// Runs one hybrid call with [cloudModel], the registry model of the role (design A5).
typedef HybridCall = Future<HybridResponse> Function(ModelEntry cloudModel);

/// Asks the user to confirm an estimated cost above the threshold (Requirement 13.3).
typedef CostConfirmation = Future<bool> Function(int maxCostMicro);

/// Every cloud AI call goes through here: resolve the model, estimate, check the credits locally, persist the
/// marker, call, deliver, and settle once per user action (Requirements 10, 34, 52; design "Flow for one user
/// action"). A user action is a [AiBundle]; [generate] and [generateStream] are a bundle of one call.
class AiGateway {
  final CloudClient _cloud;
  final CreditService _credits;
  final CreditMarkers _markers;
  final PricingConfig Function() _pricing;
  final CreditsConfig Function() _creditsConfig;
  final bool Function(Flag flag) _flag;
  final bool Function() _online;
  final DateTime Function() _now;
  final Random _random;

  /// Receives the credit and error Analytics_Events of each call (codes and buckets only).
  final void Function(AnalyticsEvent event) _event;

  AiGateway({
    required CloudClient cloud,
    required CreditService credits,
    required CreditMarkers markers,
    required PricingConfig Function() pricing,
    required CreditsConfig Function() creditsConfig,
    required bool Function(Flag flag) flag,
    required bool Function() online,
    DateTime Function()? now,
    Random? random,
    void Function(AnalyticsEvent event)? onEvent,
  }) : _cloud = cloud,
       _credits = credits,
       _markers = markers,
       _pricing = pricing,
       _creditsConfig = creditsConfig,
       _flag = flag,
       _online = online,
       _now = now ?? DateTime.now,
       _random = random ?? Random.secure(),
       _event = onEvent ?? ((_) {});

  /// Settles calls that finished before a crash and discards the others (run once at start, after sign-in).
  Future<void> recover() => _markers.recover();

  String _newRequestId() {
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return 'q${_now().toUtc().millisecondsSinceEpoch.toRadixString(36)}${List.generate(12, (_) => alphabet[_random.nextInt(alphabet.length)]).join()}';
  }

  /// Opens a Turn_Bundle: the calls made through it are settled together, as one debit, when it is closed.
  /// [requestId] reuses the id of an earlier bundle when a logical request is retried.
  AiBundle openBundle({
    required String workspaceId,
    required String actorId,
    String? sessionId,
    String? requestId,
    Duration closeWait = const Duration(seconds: 30),
  }) => AiBundle._(this, requestId ?? _newRequestId(), workspaceId, actorId, sessionId, closeWait);

  /// Steps up to the model call. Returns the prepared call or the outcome that stops it.
  Future<Object> _prepare(AiRequest request, CostConfirmation? confirm) async {
    if (!_online()) {
      return AiFailure(NetworkUnavailable(detail: 'device reported offline before the ${request.role.wire} call'));
    }
    if (request.flag != null && !_flag(request.flag!)) {
      return AiFailure(FlagDisabled(request.flag!.name, detail: 'remote flag ${request.flag!.name} is off'));
    }
    final selection = _cloud.resolve(request.role);
    if (selection == null) {
      AppLog.warning(
        LogCode.aiCallFailed,
        detail:
            'no model resolves for role=${request.role.wire} request=${request.requestId ?? '-'} '
            'failures=${_cloud.failures.map((k, v) => MapEntry(k.wire, v))}',
      );
      return AiFailure(
        ModelUnavailable(
          detail: 'no model resolves for role ${request.role.wire} (disabled, not found or no fallback)',
        ),
      );
    }
    final price = _pricing().models[selection.entry.modelId];
    if (price == null) {
      return AiFailure(
        ModelUnavailable(
          detail: 'no price for model ${selection.entry.modelId} (role ${request.role.wire}) in the pricing config',
        ),
      );
    }
    final credits = _creditsConfig();
    final maxCost = CostEstimator(_pricing().tokenRatios).maxCost(request, selection.entry, price, credits);
    final check = await _credits.preflight(
      workspaceId: request.workspaceId,
      actorId: request.actorId,
      maxCostMicro: maxCost,
    );
    _event(
      CreditPreflight(
        role: request.role.wire,
        maxCostMicro: maxCost,
        outcome: switch (check) {
          PreflightOk() => CreditOutcome.ok,
          PreflightInsufficientCredits() => CreditOutcome.insufficientCredits,
          PreflightDailyCap() => CreditOutcome.dailyCap,
          PreflightOffline() || PreflightUnsettled() => CreditOutcome.offline,
          PreflightNotConfigured() => CreditOutcome.error,
        },
      ),
    );
    switch (check) {
      case PreflightInsufficientCredits(:final requiredMicro, :final availableMicro):
        return AiFailure(
          InsufficientCredits(requiredMicro: requiredMicro, availableMicro: availableMicro),
          requiredMicro: requiredMicro,
          availableMicro: availableMicro,
        );
      case PreflightDailyCap(:final resetAt):
        return AiFailure(DailyCapReached(resetAt: resetAt));
      case PreflightOffline():
        return const AiFailure(
          NetworkUnavailable(detail: 'credit preflight: PreflightOffline (transient Firestore error)'),
        );
      case PreflightUnsettled():
        return const AiFailure(
          NetworkUnavailable(
            detail: 'credit preflight: PreflightUnsettled (a settlement report has been unsent for too long)',
          ),
        );
      case PreflightNotConfigured():
        return AiFailure(
          ServerError(
            detail:
                'credit preflight: PreflightNotConfigured (the Limits_Document is missing; an operator has not seeded '
                'limits) workspace=${request.workspaceId} actor=${request.actorId}',
          ),
        );
      case PreflightOk(:final needsConfirmation):
        if (needsConfirmation && (confirm == null || !await confirm(maxCost))) return AiDeclined(maxCost);
    }
    return _Prepared(selection, price, maxCost, credits.overrunCapPct);
  }

  /// The usage of a response as the part's billed usage and cost.
  ({Map<String, int> usage, int cost}) _bill(AiRequest request, _Prepared p, ModelUsage usage) {
    final billed = CostEstimator(_pricing().tokenRatios)
        .billedUsage(usage, p.price, inputCharacters: CostEstimator.inputCharacters(request));
    return (usage: usageToJson(billed), cost: CreditMath.cost(billed, p.price));
  }

  /// One complete call, settled on its own (a bundle of one call).
  Future<AiOutcome> generate(AiRequest request, {CostConfirmation? confirm}) async {
    final bundle = openBundle(
      workspaceId: request.workspaceId,
      actorId: request.actorId,
      sessionId: request.sessionId,
      requestId: request.requestId,
    );
    final outcome = await bundle.generate(request, confirm: confirm);
    final settlement = bundle.close();
    if (outcome is AiSuccess) {
      return AiSuccess(
        outcome.response,
        requestId: outcome.requestId,
        maxCostMicro: outcome.maxCostMicro,
        settlement: settlement,
      );
    }
    await settlement;
    return outcome;
  }

  /// One hybrid call, settled on its own (a bundle of one call). See [AiBundle.generateHybrid].
  Future<AiOutcome> generateHybrid(AiRequest request, HybridCall call, {CostConfirmation? confirm}) async {
    final bundle = openBundle(
      workspaceId: request.workspaceId,
      actorId: request.actorId,
      sessionId: request.sessionId,
      requestId: request.requestId,
    );
    final AiOutcome outcome;
    try {
      outcome = await bundle.generateHybrid(request, call, confirm: confirm);
    } on Object {
      await bundle.close();
      rethrow;
    }
    final settlement = bundle.close();
    if (outcome is AiSuccess) {
      return AiSuccess(
        outcome.response,
        requestId: outcome.requestId,
        maxCostMicro: outcome.maxCostMicro,
        settlement: settlement,
      );
    }
    await settlement;
    return outcome;
  }

  /// A streamed call, settled on its own. Chunks reach the caller as they arrive; settlement starts after the last
  /// one (or after a break, from the usage available).
  Stream<AiStreamEvent> generateStream(AiRequest request, {CostConfirmation? confirm}) async* {
    final bundle = openBundle(
      workspaceId: request.workspaceId,
      actorId: request.actorId,
      sessionId: request.sessionId,
      requestId: request.requestId,
    );
    await for (final event in bundle.generateStream(request, confirm: confirm)) {
      if (event is AiStreamDone) {
        yield AiStreamDone(error: event.error, partial: event.partial, settlement: bundle.close());
      } else {
        yield event;
      }
    }
  }
}

/// The calls of one user action, settled together as one debit (Requirement 52.4, design "Turn_Bundle"). Open it
/// with [AiGateway.openBundle], make the calls with [generate] or [generateStream] (they may overlap), then [close].
class AiBundle {
  final AiGateway _g;

  /// The bundle id: the Request_Id of the one ledger entry.
  final String id;
  final String workspaceId;
  final String actorId;
  final String? sessionId;
  final Duration _closeWait;
  bool _begun = false;
  bool _closed = false;
  bool _hadUsage = false;
  int _nextPart = 0;
  int _active = 0;
  Completer<void>? _idle;
  final Completer<SettlementResult?> _settled = Completer<SettlementResult?>();
  Future<SettlementResult?>? _closing;

  AiBundle._(this._g, this.id, this.workspaceId, this.actorId, this.sessionId, this._closeWait);

  bool get isClosed => _closed;

  /// Completes with the settlement when the bundle is closed and settled (null when nothing was charged or the
  /// settlement is queued for later).
  Future<SettlementResult?> get settlement => _settled.future;

  /// A call that starts or ends changes the number of calls the bundle waits for at close.
  void _enter() => _active++;
  void _leave() {
    if (--_active == 0) {
      _idle?.complete();
      _idle = null;
    }
  }

  /// Persists the part before its call. The first part creates the bundle marker.
  Future<PendingPart> _startPart(AiRequest request, _Prepared p) async {
    final part = PendingPart(
      partId: '${_nextPart++}',
      reason: request.reason,
      modelId: p.selection.entry.modelId,
      priceVersion: p.price.priceVersion,
      maxCostMicro: p.maxCost,
    );
    if (!_begun) {
      _begun = true;
      await _g._markers.begin(
        PendingCall(
          requestId: id,
          workspaceId: workspaceId,
          actorId: actorId,
          sessionId: sessionId,
          overrunCapPct: p.overrunPct,
          startedAt: _g._now().toUtc(),
          parts: [part],
        ),
      );
    } else {
      await _g._markers.addPart(id, part);
    }
    return part;
  }

  /// Records the usage of a finished part. After the bundle closed, the part is settled on its own.
  Future<void> _finishPart(AiRequest request, _Prepared p, PendingPart part, ModelUsage usage) async {
    final billed = _g._bill(request, p, usage);
    _hadUsage = true;
    if (!_closed) {
      await _g._markers.reportUsage(id, part.partId, usage: billed.usage, costMicro: billed.cost);
      return;
    }
    final late = '$id~${part.partId}';
    await _g._markers.begin(
      PendingCall(
        requestId: late,
        workspaceId: workspaceId,
        actorId: actorId,
        sessionId: sessionId,
        overrunCapPct: p.overrunPct,
        startedAt: _g._now().toUtc(),
        parts: [part.withUsage(billed.usage, billed.cost)],
      ),
    );
    unawaited(_g._markers.settlePending(late));
  }

  AiFailure? _guard(AiRequest request) {
    if (_closed || _closing != null) {
      return AiFailure(Unknown(detail: 'bundle $id is already closed or closing; it cannot take a new call'));
    }
    if (request.workspaceId != workspaceId) {
      return AiFailure(
        Unknown(detail: 'request workspace ${request.workspaceId} differs from bundle workspace $workspaceId'),
      );
    }
    return null;
  }

  /// One complete call of the bundle. The response is delivered at once; settlement waits for [close].
  Future<AiOutcome> generate(AiRequest request, {CostConfirmation? confirm}) async {
    final stop = _guard(request);
    if (stop != null) return stop;
    _enter();
    try {
      final prepared = await _g._prepare(request, confirm);
      if (prepared is AiOutcome) return prepared;
      final p = prepared as _Prepared;
      await _g._markers.inFlight.acquire();
      PendingPart? part;
      try {
        part = await _startPart(request, p);
        final watch = Stopwatch()..start();
        _logSent(id, part, request, p, 'cloud');
        final ModelResponse response;
        try {
          response = await _g._cloud.generate(p.selection, request);
        } on ModelCallException catch (e) {
          await _g._markers.discardPart(id, part.partId); // failed before any response: nothing is charged
          // A call the caller stopped is not an error to report.
          if (e.error is! Cancelled) {
            _g._event(AppErrorEvent(code: e.error.code, area: 'ai_${request.role.wire}', requestId: id));
            _logFailed(id, part, request, p, 'cloud', watch, e);
          }
          return AiFailure(e.error);
        }
        _logReceived(id, part, request, p, 'cloud', watch, usage: response.usage, text: response.text);
        // The selection is the model that served the request (fallback happens before the call), so it is the
        // one billed.
        await _finishPart(request, p, part, response.usage);
        return AiSuccess(response, requestId: id, maxCostMicro: p.maxCost, settlement: settlement);
      } finally {
        _g._markers.inFlight.release();
      }
    } finally {
      _leave();
    }
  }

  /// One call made through the hybrid SDK (design A5). The credit check runs at the cloud price of the role, because
  /// the SDK may answer from the cloud; [call] then runs with the registry model of the role as its cloud model. An
  /// on-device answer is free; a cloud answer is settled from its usage metadata, or from an estimate of the input and
  /// the text when the SDK reported none. A [HybridException] with the code `cancelled` is rethrown.
  Future<AiOutcome> generateHybrid(AiRequest request, HybridCall call, {CostConfirmation? confirm}) async {
    final stop = _guard(request);
    if (stop != null) return stop;
    _enter();
    try {
      final prepared = await _g._prepare(request, confirm);
      if (prepared is AiOutcome) return prepared;
      final p = prepared as _Prepared;
      await _g._markers.inFlight.acquire();
      try {
        final part = await _startPart(request, p);
        final watch = Stopwatch()..start();
        _logSent(id, part, request, p, 'hybrid');
        final HybridResponse answer;
        try {
          answer = await call(p.selection.entry);
        } on HybridException catch (e, s) {
          await _g._markers.discardPart(id, part.partId); // no answer: nothing is charged
          if (e.code == kHybridCancelled) rethrow;
          _g._event(AppErrorEvent(code: 'hybrid_${e.code}', area: 'ai_${request.role.wire}', requestId: id));
          final detail = 'hybrid call failed with code ${e.code}';
          final error = e.code == kHybridTimeout
              ? Timeout(detail: detail, cause: e, causeStack: e.causeStack ?? s)
              : ServerError(detail: detail, cause: e, causeStack: e.causeStack ?? s);
          _logFailed(id, part, request, p, 'hybrid', watch, error);
          return AiFailure(error);
        }
        final onDevice = answer.source == InferenceSource.onDevice;
        _logReceived(
          id,
          part,
          request,
          p,
          'hybrid',
          watch,
          usage: answer.usage,
          text: answer.text,
          onDevice: onDevice,
        );
        if (onDevice) {
          await _g._markers.discardPart(id, part.partId);
        } else {
          final usage =
              answer.usage ??
              CostEstimator(_g._pricing().tokenRatios)
                  .partialUsage(request, p.price, outputCharacters: answer.text.length);
          await _finishPart(request, p, part, usage);
        }
        return AiSuccess(
          ModelResponse(
            text: answer.text,
            modelId: p.selection.entry.modelId,
            servedRole: p.selection.served,
            usage: answer.usage ?? const ModelUsage(),
            onDevice: onDevice,
          ),
          requestId: id,
          maxCostMicro: p.maxCost,
          settlement: settlement,
        );
      } finally {
        _g._markers.inFlight.release();
      }
    } finally {
      _leave();
    }
  }

  /// A streamed call of the bundle. Chunks reach the caller as they arrive. [AiStreamDone.settlement] completes when
  /// the bundle settles.
  Stream<AiStreamEvent> generateStream(AiRequest request, {CostConfirmation? confirm}) async* {
    final stop = _guard(request);
    if (stop != null) {
      yield AiStreamDone(error: stop.error, settlement: settlement);
      return;
    }
    _enter();
    var left = false;
    void leave() {
      if (!left) _leave();
      left = true;
    }

    try {
      final prepared = await _g._prepare(request, confirm);
      if (prepared is AiFailure) {
        yield AiStreamDone(error: prepared.error, settlement: settlement);
        return;
      }
      if (prepared is AiDeclined) {
        yield AiStreamDone(settlement: settlement);
        return;
      }
      final p = prepared as _Prepared;
      await _g._markers.inFlight.acquire();
      var released = false;
      void release() {
        if (!released) _g._markers.inFlight.release();
        released = true;
      }

      try {
        final part = await _startPart(request, p);
        final watch = Stopwatch()..start();
        int? firstChunkMs;
        _logSent(id, part, request, p, 'stream');
        yield AiStreamStarted(
          requestId: id,
          modelId: p.selection.entry.modelId,
          servedRole: p.selection.served,
          maxCostMicro: p.maxCost,
        );
        ModelUsage? usage;
        var outputText = '';
        AppError? error;
        try {
          await for (final chunk in _g._cloud.generateStream(p.selection, request)) {
            firstChunkMs ??= watch.elapsedMilliseconds;
            if (chunk.usage != null) usage = chunk.usage;
            if (chunk.text.isNotEmpty) {
              outputText += chunk.text;
              yield AiStreamText(chunk.text);
            }
            if (chunk.audio != null) yield AiStreamAudio(chunk.audio!);
          }
        } on ModelCallException catch (e) {
          error = e.error;
          _g._event(AppErrorEvent(code: e.error.code, area: 'ai_${request.role.wire}', requestId: id));
          _logFailed(id, part, request, p, 'stream', watch, e);
        }
        if (error == null) {
          _logReceived(
            id,
            part,
            request,
            p,
            'stream',
            watch,
            usage: usage,
            text: outputText,
            firstChunkMs: firstChunkMs,
          );
        }
        if (usage == null && outputText.isEmpty) {
          await _g._markers.discardPart(id, part.partId);
          yield AiStreamDone(
            error: error ?? const Unknown(detail: 'stream ended with no usage and no text, and no error was reported'),
            settlement: settlement,
          );
          return;
        }
        // A broken stream without reported usage is billed for the estimated input and the text delivered.
        final billedUsage =
            usage ??
            CostEstimator(_g._pricing().tokenRatios).partialUsage(request, p.price, outputCharacters: outputText.length);
        await _finishPart(request, p, part, billedUsage);
        release();
        leave();
        yield AiStreamDone(error: error, partial: error != null, settlement: settlement);
      } finally {
        release();
      }
    } finally {
      leave();
    }
  }

  /// Ends the bundle and settles it once: waits for calls still running (at most the close wait), then runs the
  /// settlement of the parts that have usage. A bundle without usage charges nothing. Safe to call more than once.
  Future<SettlementResult?> close() => _closing ??= _close();

  Future<SettlementResult?> _close() async {
    if (_active > 0) {
      final idle = _idle ??= Completer<void>();
      await idle.future.timeout(_closeWait, onTimeout: () {});
    }
    _closed = true;
    SettlementResult? result;
    try {
      if (_begun) {
        result = await _g._markers.settlePending(id);
        if (_hadUsage) {
          _g._event(
            CreditSettle(
              role: 'bundle',
              chargedMicro: result?.chargedMicro ?? 0,
              outcome: result == null ? CreditOutcome.deferred : CreditOutcome.ok,
              requestId: id,
            ),
          );
        }
      }
    } finally {
      if (!_settled.isCompleted) _settled.complete(result);
    }
    return result;
  }
}

class _Prepared {
  final ModelSelection selection;
  final ModelPrice price;
  final int maxCost;
  final int overrunPct;
  const _Prepared(this.selection, this.price, this.maxCost, this.overrunPct);
}

int _sum(Iterable<int> values) => values.fold(0, (a, b) => a + b);

/// What the log says about a call before it goes out: ids, the role asked for and the model that serves it.
String _callDetail(String bundleId, PendingPart part, AiRequest request, _Prepared p, String path) =>
    'bundle=$bundleId part=${part.partId} role=${request.role.wire} served=${p.selection.served.wire} '
    'model=${p.selection.entry.modelId} path=$path'
    '${p.selection.isFallback ? ' fallback=${p.selection.skipped.map((e) => '${e.$1.wire}:${e.$2.name}').join(',')}' : ''}'
    ' session=${request.sessionId ?? '-'}';

void _logSent(String bundleId, PendingPart part, AiRequest request, _Prepared p, String path) => AppLog.info(
  LogCode.aiRequestSent,
  detail: _callDetail(bundleId, part, request, p, path),
  fields: {'maxCostMicro': p.maxCost, 'timeoutMs': p.selection.entry.timeoutMs, 'turns': request.turns.length},
);

void _logReceived(
  String bundleId,
  PendingPart part,
  AiRequest request,
  _Prepared p,
  String path,
  Stopwatch watch, {
  ModelUsage? usage,
  String text = '',
  bool onDevice = false,
  int? firstChunkMs,
  bool partial = false,
}) => AppLog.info(
  LogCode.aiResponseReceived,
  detail:
      '\n${_callDetail(bundleId, part, request, p, path)} source=${onDevice ? 'device' : 'cloud'}'
      '${partial ? ' partial=true' : ''}',
  fields: {
    'elapsedMs': watch.elapsedMilliseconds,
    'firstChunkMs': ?firstChunkMs,
    'chars': text.length,
    if (usage != null) ...{
      'promptTokens': _sum(usage.prompt.values),
      'outputTokens': _sum(usage.candidates.values),
      'thoughtTokens': usage.thoughts,
    },
    'responseTextSnippet': text.substring(0, min(300, text.length)),
  },
);

void _logFailed(
  String bundleId,
  PendingPart part,
  AiRequest request,
  _Prepared p,
  String path,
  Stopwatch watch,
  Object error,
) => AppLog.error(
  LogCode.aiCallFailed,
  error: error,
  detail: _callDetail(bundleId, part, request, p, path),
  fields: {'elapsedMs': watch.elapsedMilliseconds},
);
