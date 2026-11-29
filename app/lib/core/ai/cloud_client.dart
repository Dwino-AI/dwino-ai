// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/utils/backoff.dart';

/// A model call failed. [error] is the category shown to the user; [countsAsFailure] marks server and rate-limit
/// errors that count toward the fallback; [notFound] marks a model the service does not know.
class ModelCallException implements Exception {
  final AppError error;
  final bool countsAsFailure;
  final bool notFound;

  /// True when part of a streamed response had already been delivered.
  final bool partial;
  const ModelCallException(this.error, {this.countsAsFailure = false, this.notFound = false, this.partial = false});

  @override
  String toString() =>
      'ModelCallException(error: $error, countsAsFailure: $countsAsFailure, notFound: $notFound, '
      'partial: $partial)';
}

/// The transport to the model service. The Firebase AI Logic implementation is [FirebaseAiEndpoint]; tests use a
/// fake. It throws [ModelCallException] only.
abstract interface class ModelEndpoint {
  Future<ModelResponse> generate(ModelEntry entry, ModelRole role, AiRequest request);
  Stream<ModelChunk> generateStream(ModelEntry entry, ModelRole role, AiRequest request);
}

/// A role switched to its fallback (Requirement 31.6). The session records it as an event and Analytics as
/// `model_fallback`; both listen to [CloudClient.fallbacks].
class ModelFallback {
  final ModelRole role;
  final ModelRole? to;
  final FallbackReason reason;
  final String? sessionId;
  const ModelFallback({required this.role, required this.to, required this.reason, this.sessionId});

  /// The code of the `system` Session_Event the session appends, for example `model_fallback:tutor_llm:failures`.
  String get eventCode => 'model_fallback:${role.wire}:${reason.name}';
}

/// How long a role that failed [kFailuresBeforeFallback] times in a row stays on its fallback before its own model is
/// tried again. A failure is a passing condition (rate limit, outage), never a permanent verdict.
const Duration kFailureCooldown = Duration(seconds: 60);

/// How long a model reported missing is skipped before it is tried again.
const Duration kNotFoundCooldown = Duration(minutes: 5);

/// Calls cloud models by role: picks the model from the Model_Registry, retries rate limits with backoff, counts
/// consecutive failures per role and falls back (Requirements 8, 31, 34.6). Failures and missing-model reports expire,
/// and a role never ends up without a model only because of them: its own model is then tried anyway.
class CloudClient {
  final ModelEndpoint _endpoint;
  final ModelsConfig Function() _models;
  final PricingConfig Function() _pricing;
  final Backoff _rateLimitBackoff;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _now;
  final Map<ModelRole, int> _failures = {};
  final Map<ModelRole, DateTime> _failedAt = {};
  final Map<ModelRole, DateTime> _notFoundAt = {};
  final _fallbacks = StreamController<ModelFallback>.broadcast();

  CloudClient({
    required ModelEndpoint endpoint,
    required ModelsConfig Function() models,
    required PricingConfig Function() pricing,
    Backoff rateLimitBackoff = Backoff.rateLimited,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
  }) : _endpoint = endpoint,
       _models = models,
       _pricing = pricing,
       _rateLimitBackoff = rateLimitBackoff,
       _sleep = sleep ?? Future<void>.delayed,
       _now = now ?? DateTime.now;

  Stream<ModelFallback> get fallbacks => _fallbacks.stream;

  /// The failure counts that still count: a role's count is dropped [kFailureCooldown] after its last failure.
  Map<ModelRole, int> get failures {
    _expire();
    return Map.unmodifiable(_failures);
  }

  void _expire() {
    final now = _now();
    for (final role in [..._failedAt.keys]) {
      if (now.difference(_failedAt[role]!) >= kFailureCooldown) {
        _failedAt.remove(role);
        _failures.remove(role);
      }
    }
    _notFoundAt.removeWhere((_, at) => now.difference(at) >= kNotFoundCooldown);
  }

  /// The model a request of [role] would use now, or null when the role has no usable model (disabled, not priced or
  /// without an entry). Failures alone never make it null: when every model of the chain is skipped for failures or a
  /// missing-model report, the role's own model is tried anyway.
  ModelSelection? resolve(ModelRole role) {
    _expire();
    final selection = selectModel(role, _models(), _pricing(), failures: _failures, notFound: _notFoundAt.keys.toSet());
    if (selection != null) return selection;
    final lastResort = selectModel(role, _models(), _pricing());
    if (lastResort != null) {
      AppLog.warning(
        LogCode.aiRoleLastResort,
        detail:
            'role=${role.wire} every model of the chain was skipped after failures; trying ${lastResort.entry.modelId} '
            'anyway',
        fields: {for (final e in _failures.entries) 'failures_${e.key.wire}': e.value},
      );
    }
    return lastResort;
  }

  void _report(ModelSelection selection, String? sessionId) {
    if (!selection.isFallback) return;
    final (role, reason) = selection.skipped.first;
    _fallbacks.add(ModelFallback(role: role, to: selection.served, reason: reason, sessionId: sessionId));
  }

  void _recordFailure(ModelRole role, ModelCallException e, String? sessionId) {
    final before = resolve(role);
    if (e.notFound) _notFoundAt[role] = _now();
    if (e.countsAsFailure) {
      _failures[role] = (_failures[role] ?? 0) + 1;
      _failedAt[role] = _now();
    }
    final after = resolve(role);
    // Announce the switch once, at the moment the role stops using its model.
    if (before?.served == role && after?.served != role) {
      AppLog.warning(
        LogCode.aiRoleFallback,
        detail:
            'role=${role.wire} switched to ${after?.served.wire ?? 'nothing'} '
            'reason=${e.notFound ? FallbackReason.notFound.name : FallbackReason.failures.name} '
            'for ${(e.notFound ? kNotFoundCooldown : kFailureCooldown).inSeconds}s',
        fields: {'failures': _failures[role] ?? 0},
      );
      _fallbacks.add(
        ModelFallback(
          role: role,
          to: after?.served,
          reason: e.notFound ? FallbackReason.notFound : FallbackReason.failures,
          sessionId: sessionId,
        ),
      );
    }
  }

  /// One complete call with [selection]. Rate limits are retried with backoff (3 attempts in total).
  Future<ModelResponse> generate(ModelSelection selection, AiRequest request) async {
    _report(selection, request.sessionId);
    for (var attempt = 0; ; attempt++) {
      if (request.cancel?.isCancelled ?? false) throw const ModelCallException(Cancelled(detail: 'cancelled before the call'));
      try {
        final response = await _endpoint.generate(selection.entry, selection.served, request);
        _succeeded(selection.served);
        return response;
      } on ModelCallException catch (e) {
        final retry = e.error is RateLimited && _rateLimitBackoff.allows(attempt + 1);
        if (!retry) {
          // One failure per request: the retries of a rate limit are one request, not three.
          _recordFailure(selection.served, e, request.sessionId);
          rethrow;
        }
        final wait = _rateLimitBackoff.delay(attempt, _random);
        _logRetry(selection, attempt, wait);
        await _sleep(wait);
      }
    }
  }

  /// A streamed call. Rate limits before the first chunk are retried; an error after a chunk ends the stream with a
  /// partial [ModelCallException].
  Stream<ModelChunk> generateStream(ModelSelection selection, AiRequest request) async* {
    _report(selection, request.sessionId);
    for (var attempt = 0; ; attempt++) {
      var delivered = false;
      try {
        await for (final chunk in _endpoint.generateStream(selection.entry, selection.served, request)) {
          delivered = true;
          yield chunk;
        }
        _succeeded(selection.served);
        return;
      } on ModelCallException catch (e) {
        final retry = !delivered && e.error is RateLimited && _rateLimitBackoff.allows(attempt + 1);
        if (!retry) {
          _recordFailure(selection.served, e, request.sessionId);
          if (delivered) throw ModelCallException(e.error, countsAsFailure: e.countsAsFailure, partial: true);
          rethrow;
        }
        final wait = _rateLimitBackoff.delay(attempt, _random);
        _logRetry(selection, attempt, wait);
        await _sleep(wait);
      }
    }
  }

  /// A call worked: the role's failure count and a missing-model report no longer apply.
  void _succeeded(ModelRole role) {
    _failures.remove(role);
    _failedAt.remove(role);
    _notFoundAt.remove(role);
  }

  void _logRetry(ModelSelection selection, int attempt, Duration wait) => AppLog.warning(
    LogCode.aiRequestRetry,
    detail: 'role=${selection.served.wire} model=${selection.entry.modelId} cause=rate_limited',
    fields: {'attempt': attempt + 1, 'waitMs': wait.inMilliseconds},
  );

  final Random _random = Random();

  Future<void> dispose() => _fallbacks.close();
}
