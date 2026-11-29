import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/firebase_ai_endpoint.dart';
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:firebase_ai/firebase_ai.dart' as fai;
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:http/http.dart' as http;

import 'dart:async';

/// Fails with the queued errors first, then answers.
class FakeEndpoint implements ModelEndpoint {
  final errors = <ModelCallException>[];
  final calls = <String>[];
  @override
  Future<ModelResponse> generate(ModelEntry entry, ModelRole role, AiRequest request) async {
    calls.add(entry.modelId);
    if (errors.isNotEmpty) throw errors.removeAt(0);
    return ModelResponse(text: 'ok', modelId: entry.modelId, servedRole: role, usage: const ModelUsage());
  }

  @override
  Stream<ModelChunk> generateStream(ModelEntry entry, ModelRole role, AiRequest request) async* {
    calls.add(entry.modelId);
    yield const ModelChunk(text: 'a');
    if (errors.isNotEmpty) throw errors.removeAt(0);
    yield const ModelChunk(
      text: 'b',
      usage: ModelUsage(candidates: {Modality.text: 2}),
    );
  }
}

ModelEntry _entry(String id, {ModelRole? fallback, bool enabled = true}) => ModelEntry(
  modelId: id,
  enabled: enabled,
  maxOutputTokens: 100,
  timeoutMs: 1000,
  fallbackRole: fallback,
  inputModalities: const {Modality.text},
  streaming: true,
);

ModelPrice _price() => ModelPrice(priceVersion: 'p', effectiveFrom: DateTime.utc(2026), rates: const {});

const _request = AiRequest(
  role: ModelRole.tutorLlm,
  turns: [
    PromptTurn.user([TextPart('hi')]),
  ],
  workspaceId: 'p-u1',
  actorId: 'u1',
  sessionId: 's1',
  reason: LedgerReason.tutorTurn,
);

void main() {
  late FakeEndpoint endpoint;
  late CloudClient client;
  late List<ModelFallback> fallbacks;
  var clock = DateTime.utc(2026, 1, 1);
  var models = ModelsConfig(
    roles: {
      ModelRole.tutorLlm: _entry('main', fallback: ModelRole.summaryLlm),
      ModelRole.summaryLlm: _entry('backup'),
    },
  );
  final pricing = PricingConfig(
    models: {'main': _price(), 'backup': _price()},
    tokenRatios: const TokenRatios(
      videoTokensPerSecond: 1,
      audioTokensPerSecond: 1,
      imageTokensPerTile: 1,
      charactersPerToken: 4,
    ),
  );

  setUp(() {
    endpoint = FakeEndpoint();
    fallbacks = [];
    client = CloudClient(
      endpoint: endpoint,
      models: () => models,
      pricing: () => pricing,
      rateLimitBackoff: const Backoff(base: Duration(milliseconds: 1), cap: Duration(milliseconds: 8), maxAttempts: 3),
      sleep: (_) async {},
      now: () => clock,
    );
    client.fallbacks.listen(fallbacks.add);
  });

  test('3 consecutive server errors switch the role to its fallback, once, and the fallback serves next', () async {
    for (var i = 0; i < 3; i++) {
      endpoint.errors.add(const ModelCallException(ServerError(), countsAsFailure: true));
      await expectLater(
        client.generate(client.resolve(ModelRole.tutorLlm)!, _request),
        throwsA(isA<ModelCallException>()),
      );
    }
    await pumpEventQueue();
    expect(fallbacks.single.reason, FallbackReason.failures);
    expect(fallbacks.single.to, ModelRole.summaryLlm);
    expect(fallbacks.single.eventCode, 'model_fallback:tutor_llm:failures');
    final selection = client.resolve(ModelRole.tutorLlm)!;
    expect(selection.served, ModelRole.summaryLlm);
    final response = await client.generate(selection, _request);
    expect(response.modelId, 'backup'); // billed model = serving model
  });

  test('a success resets the failure count', () async {
    endpoint.errors.addAll(List.filled(2, const ModelCallException(ServerError(), countsAsFailure: true)));
    for (var i = 0; i < 2; i++) {
      await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    }
    await client.generate(client.resolve(ModelRole.tutorLlm)!, _request);
    expect(client.failures[ModelRole.tutorLlm], isNull);
  });

  test('a model reported not found falls back at once', () async {
    endpoint.errors.add(const ModelCallException(ModelUnavailable(), notFound: true));
    await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    expect(client.resolve(ModelRole.tutorLlm)!.served, ModelRole.summaryLlm);
    await pumpEventQueue();
    expect(fallbacks.single.reason, FallbackReason.notFound);
  });

  test('rate limits are retried with backoff up to 3 attempts', () async {
    endpoint.errors.addAll(List.filled(2, const ModelCallException(RateLimited(), countsAsFailure: true)));
    final r = await client.generate(client.resolve(ModelRole.tutorLlm)!, _request);
    expect(r.text, 'ok');
    expect(endpoint.calls, ['main', 'main', 'main']);
    endpoint.errors.addAll(List.filled(3, const ModelCallException(RateLimited(), countsAsFailure: true)));
    await expectLater(
      client.generate(client.resolve(ModelRole.tutorLlm)!, _request),
      throwsA(isA<ModelCallException>()),
    );
  });

  test('one rate-limited request is one failure, not one per retry', () async {
    endpoint.errors.addAll(List.filled(3, const ModelCallException(RateLimited(), countsAsFailure: true)));
    await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    expect(endpoint.calls, hasLength(3));
    expect(client.failures[ModelRole.tutorLlm], 1);
    expect(client.resolve(ModelRole.tutorLlm)!.served, ModelRole.tutorLlm);
  });

  test('failures expire, so the role returns to its own model', () async {
    for (var i = 0; i < 3; i++) {
      endpoint.errors.add(const ModelCallException(ServerError(), countsAsFailure: true));
      await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    }
    expect(client.resolve(ModelRole.tutorLlm)!.served, ModelRole.summaryLlm);
    clock = clock.add(kFailureCooldown);
    expect(client.resolve(ModelRole.tutorLlm)!.served, ModelRole.tutorLlm);
    expect(client.failures, isEmpty);
  });

  test('a role without a fallback is never left without a model by failures or a missing-model report', () async {
    models = ModelsConfig(roles: {ModelRole.tutorLlm: _entry('main')});
    for (var i = 0; i < 3; i++) {
      endpoint.errors.add(const ModelCallException(ServerError(), countsAsFailure: true));
      await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    }
    expect(client.resolve(ModelRole.tutorLlm)!.served, ModelRole.tutorLlm);
    endpoint.errors.add(const ModelCallException(ModelUnavailable(), notFound: true));
    await expectLater(client.generate(client.resolve(ModelRole.tutorLlm)!, _request), throwsA(anything));
    final response = await client.generate(client.resolve(ModelRole.tutorLlm)!, _request);
    expect(response.text, 'ok');
    models = ModelsConfig(
      roles: {
        ModelRole.tutorLlm: _entry('main', fallback: ModelRole.summaryLlm),
        ModelRole.summaryLlm: _entry('backup'),
      },
    );
  });

  test('a message that only contains "generate" is not a rate limit', () {
    expect(FirebaseAiEndpoint.mapError(fai.ServerException('failed to generate content')).error, isA<ServerError>());
    expect(FirebaseAiEndpoint.mapError(fai.ServerException('Resource exhausted (429)')).error, isA<RateLimited>());
  });

  test('a disabled role uses its fallback and reports it; no fallback means unavailable', () async {
    models = ModelsConfig(
      roles: {
        ModelRole.tutorLlm: _entry('main', fallback: ModelRole.summaryLlm, enabled: false),
        ModelRole.summaryLlm: _entry('backup'),
      },
    );
    final s = client.resolve(ModelRole.tutorLlm)!;
    expect((s.served, s.skipped.single.$2), (ModelRole.summaryLlm, FallbackReason.disabled));
    await client.generate(s, _request);
    await pumpEventQueue();
    expect(fallbacks.single.reason, FallbackReason.disabled);
    models = ModelsConfig(roles: {ModelRole.tutorLlm: _entry('main', enabled: false)});
    expect(client.resolve(ModelRole.tutorLlm), isNull);
  });

  test('an error after streamed text is marked partial', () async {
    models = ModelsConfig(roles: {ModelRole.tutorLlm: _entry('main')});
    endpoint.errors.add(const ModelCallException(ServerError(), countsAsFailure: true));
    final chunks = <String>[];
    Object? error;
    try {
      await for (final c in client.generateStream(client.resolve(ModelRole.tutorLlm)!, _request)) {
        chunks.add(c.text);
      }
    } catch (e) {
      error = e;
    }
    expect(chunks, ['a']);
    expect((error as ModelCallException).partial, isTrue);
  });

  group('Firebase AI Logic mapping', () {
    test('errors map to categories without messages', () {
      expect(FirebaseAiEndpoint.mapError(fai.QuotaExceeded('q')).error, isA<RateLimited>());
      expect(FirebaseAiEndpoint.mapError(fai.ServerException('models/x is not found')).notFound, isTrue);
      expect(FirebaseAiEndpoint.mapError(fai.ServerException('internal')).countsAsFailure, isTrue);
      expect(FirebaseAiEndpoint.mapError(TimeoutException('t')).error, isA<Timeout>());
      expect(FirebaseAiEndpoint.mapError(http.ClientException('socket')).error, isA<NetworkUnavailable>());
      expect(FirebaseAiEndpoint.mapError(StateError('x')).error, isA<Unknown>());
    });
    test('the request becomes Firebase AI contents with the right roles', () {
      final contents = FirebaseAiEndpoint.contents(
        const AiRequest(
          role: ModelRole.tutorLlm,
          turns: [
            PromptTurn.user([TextPart('q')]),
            PromptTurn.model([TextPart('a')]),
          ],
          workspaceId: 'w',
          actorId: 'u',
          reason: LedgerReason.tutorTurn,
        ),
      );
      expect(contents.map((c) => c.role), ['user', 'model']);
    });
    test('missing usage is empty', () => expect(FirebaseAiEndpoint.usageOf(null).isEmpty, isTrue));
  });
}
