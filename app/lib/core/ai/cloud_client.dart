// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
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

/// Calls cloud models by role: picks the model from the Model_Registry, retries rate limits with backoff, counts
/// consecutive failures per role and falls back (Requirements 8, 31, 34.6).
class CloudClient {
  final ModelEndpoint _endpoint;
  final ModelsConfig Function() _models;
  final PricingConfig Function() _pricing;
  final Backoff _rateLimitBackoff;
  final Future<void> Function(Duration) _sleep;
  final Map<ModelRole, int> _failures = {};
  final Set<ModelRole> _notFound = {};
  final _fallbacks = StreamController<ModelFallback>.broadcast();

  CloudClient({
    required ModelEndpoint endpoint,
    required ModelsConfig Function() models,
    required PricingConfig Function() pricing,
    Backoff rateLimitBackoff = Backoff.rateLimited,
    Future<void> Function(Duration)? sleep,
  }) : _endpoint = endpoint,
       _models = models,
       _pricing = pricing,
       _rateLimitBackoff = rateLimitBackoff,
       _sleep = sleep ?? Future<void>.delayed;

  Stream<ModelFallback> get fallbacks => _fallbacks.stream;
  Map<ModelRole, int> get failures => Map.unmodifiable(_failures);

  /// The model a request of [role] would use now, or null when the role is unavailable.
  ModelSelection? resolve(ModelRole role) =>
      selectModel(role, _models(), _pricing(), failures: _failures, notFound: _notFound);

  void _report(ModelSelection selection, String? sessionId) {
    if (!selection.isFallback) return;
    final (role, reason) = selection.skipped.first;
    _fallbacks.add(ModelFallback(role: role, to: selection.served, reason: reason, sessionId: sessionId));
  }

  void _recordFailure(ModelRole role, ModelCallException e, String? sessionId) {
    final before = resolve(role);
    if (e.notFound) _notFound.add(role);
    if (e.countsAsFailure) _failures[role] = (_failures[role] ?? 0) + 1;
    final after = resolve(role);
    // Announce the switch once, at the moment the role stops using its model.
    if (before?.served == role && after?.served != role) {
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
      try {
        final response = await _endpoint.generate(selection.entry, selection.served, request);
        _failures.remove(selection.served);
        return response;
      } on ModelCallException catch (e) {
        _recordFailure(selection.served, e, request.sessionId);
        final retry = e.error is RateLimited && _rateLimitBackoff.allows(attempt + 1);
        if (!retry) rethrow;
        await _sleep(_rateLimitBackoff.delay(attempt, _random));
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
        _failures.remove(selection.served);
        return;
      } on ModelCallException catch (e) {
        _recordFailure(selection.served, e, request.sessionId);
        if (delivered) throw ModelCallException(e.error, countsAsFailure: e.countsAsFailure, partial: true);
        final retry = e.error is RateLimited && _rateLimitBackoff.allows(attempt + 1);
        if (!retry) rethrow;
        await _sleep(_rateLimitBackoff.delay(attempt, _random));
      }
    }
  }

  final Random _random = Random();

  Future<void> dispose() => _fallbacks.close();
}
