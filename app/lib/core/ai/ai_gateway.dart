// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/cost_estimator.dart';
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/credits/credit_markers.dart';
import 'package:dwino_ai/core/credits/credit_math.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/utils/app_error.dart';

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

/// Asks the user to confirm an estimated cost above the threshold (Requirement 13.3).
typedef CostConfirmation = Future<bool> Function(int maxCostMicro);

/// Every cloud AI request goes through here: resolve the model, estimate, pre-flight, persist the marker, call,
/// deliver, then settle (Requirements 10, 34, 52; design "Flow for one cloud call").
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

  /// Steps up to the model call. Returns the prepared call or the outcome that stops it.
  Future<Object> _prepare(AiRequest request, CostConfirmation? confirm) async {
    if (!_online()) return const AiFailure(NetworkUnavailable());
    if (request.flag != null && !_flag(request.flag!)) return AiFailure(FlagDisabled(request.flag!.name));
    final selection = _cloud.resolve(request.role);
    if (selection == null) return const AiFailure(ModelUnavailable());
    final price = _pricing().models[selection.entry.modelId];
    if (price == null) return const AiFailure(ModelUnavailable());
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
      case PreflightOffline() || PreflightUnsettled():
        return const AiFailure(NetworkUnavailable());
      case PreflightNotConfigured():
        return const AiFailure(ServerError());
      case PreflightOk(:final needsConfirmation):
        if (needsConfirmation && (confirm == null || !await confirm(maxCost))) return AiDeclined(maxCost);
    }
    final requestId = request.requestId ?? _newRequestId();
    return _Prepared(requestId, selection, price, maxCost, credits.overrunCapPct);
  }

  PendingCall _marker(AiRequest r, _Prepared p) => PendingCall(
    requestId: p.requestId,
    workspaceId: r.workspaceId,
    actorId: r.actorId,
    sessionId: r.sessionId,
    reason: r.reason,
    modelId: p.selection.entry.modelId,
    priceVersion: p.price.priceVersion,
    maxCostMicro: p.maxCost,
    overrunCapPct: p.overrunPct,
    startedAt: _now().toUtc(),
  );

  /// Records the usage on the marker and settles. The caller already has the response.
  Future<SettlementResult?> _settle(AiRequest request, _Prepared p, ModelUsage usage) async {
    final estimator = CostEstimator(_pricing().tokenRatios);
    final billed = estimator.billedUsage(usage, p.price, inputCharacters: CostEstimator.inputCharacters(request));
    final cost = CreditMath.cost(billed, p.price);
    await _markers.reportUsage(p.requestId, usage: usageToJson(billed), costMicro: cost);
    final result = await _markers.settlePending(p.requestId);
    _event(
      CreditSettle(
        role: request.role.wire,
        chargedMicro: result?.chargedMicro ?? cost,
        outcome: result == null ? CreditOutcome.deferred : CreditOutcome.ok,
        requestId: p.requestId,
      ),
    );
    return result;
  }

  /// One complete call.
  Future<AiOutcome> generate(AiRequest request, {CostConfirmation? confirm}) async {
    final prepared = await _prepare(request, confirm);
    if (prepared is AiOutcome) return prepared;
    final p = prepared as _Prepared;
    await _markers.inFlight.acquire();
    try {
      await _markers.begin(_marker(request, p));
      final ModelResponse response;
      try {
        response = await _cloud.generate(p.selection, request);
      } on ModelCallException catch (e) {
        await _markers.discard(p.requestId); // failed before any response: nothing is charged
        _event(AppErrorEvent(code: e.error.code, area: 'ai_${request.role.wire}', requestId: p.requestId));
        return AiFailure(e.error);
      }
      // The selection is the model that served the request (fallback happens before the call), so it is the one billed.
      final settlement = _settle(request, p, response.usage);
      return AiSuccess(response, requestId: p.requestId, maxCostMicro: p.maxCost, settlement: settlement);
    } finally {
      _markers.inFlight.release();
    }
  }

  /// A streamed call. Chunks reach the caller as they arrive; settlement starts after the last one (or after a
  /// break, from the usage available).
  Stream<AiStreamEvent> generateStream(AiRequest request, {CostConfirmation? confirm}) async* {
    final prepared = await _prepare(request, confirm);
    if (prepared is AiFailure) {
      yield AiStreamDone(error: prepared.error, settlement: Future.value());
      return;
    }
    if (prepared is AiDeclined) {
      yield AiStreamDone(settlement: Future.value());
      return;
    }
    final p = prepared as _Prepared;
    await _markers.inFlight.acquire();
    var released = false;
    void release() {
      if (!released) _markers.inFlight.release();
      released = true;
    }

    try {
      await _markers.begin(_marker(request, p));
      yield AiStreamStarted(
        requestId: p.requestId,
        modelId: p.selection.entry.modelId,
        servedRole: p.selection.served,
        maxCostMicro: p.maxCost,
      );
      ModelUsage? usage;
      var outputChars = 0;
      AppError? error;
      try {
        await for (final chunk in _cloud.generateStream(p.selection, request)) {
          if (chunk.usage != null) usage = chunk.usage;
          if (chunk.text.isNotEmpty) {
            outputChars += chunk.text.length;
            yield AiStreamText(chunk.text);
          }
          if (chunk.audio != null) yield AiStreamAudio(chunk.audio!);
        }
      } on ModelCallException catch (e) {
        error = e.error;
        _event(AppErrorEvent(code: e.error.code, area: 'ai_${request.role.wire}', requestId: p.requestId));
      }
      if (usage == null && outputChars == 0) {
        await _markers.discard(p.requestId);
        yield AiStreamDone(error: error ?? const Unknown(), settlement: Future.value());
        return;
      }
      // A broken stream without reported usage is billed for the estimated input and the text delivered.
      final billedUsage =
          usage ?? CostEstimator(_pricing().tokenRatios).partialUsage(request, p.price, outputCharacters: outputChars);
      release();
      yield AiStreamDone(error: error, partial: error != null, settlement: _settle(request, p, billedUsage));
    } finally {
      release();
    }
  }
}

class _Prepared {
  final String requestId;
  final ModelSelection selection;
  final ModelPrice price;
  final int maxCost;
  final int overrunPct;
  const _Prepared(this.requestId, this.selection, this.price, this.maxCost, this.overrunPct);
}
