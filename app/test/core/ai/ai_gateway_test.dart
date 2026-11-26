import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

import '../../helpers/config_fixtures.dart';
import '../../helpers/pending_fixtures.dart';

/// What one call of `FakeModel` (1000 text tokens in, 200 out) costs at the default prices.
const int kCallCostMicro = 3000;

/// Scripted model endpoint.
class FakeModel implements ModelEndpoint {
  final calls = <String>[];
  ModelCallException? failBeforeResponse;
  bool breakStreamAfterFirstChunk = false;
  Future<void>? hold;
  ModelUsage usage = const ModelUsage(prompt: {Modality.text: 1000}, candidates: {Modality.text: 200});

  @override
  Future<ModelResponse> generate(ModelEntry entry, ModelRole role, AiRequest request) async {
    calls.add(entry.modelId);
    await hold;
    final f = failBeforeResponse;
    if (f != null) throw f;
    return ModelResponse(text: 'answer', modelId: entry.modelId, servedRole: role, usage: usage);
  }

  @override
  Stream<ModelChunk> generateStream(ModelEntry entry, ModelRole role, AiRequest request) async* {
    calls.add(entry.modelId);
    final f = failBeforeResponse;
    if (f != null) throw f;
    yield const ModelChunk(text: 'Hello ');
    if (breakStreamAfterFirstChunk) throw const ModelCallException(ServerError(), countsAsFailure: true);
    yield ModelChunk(text: 'world', usage: usage);
  }
}

/// The client credit service with switchable connectivity to the settlement transaction.
class SwitchableCredits extends ClientCreditService {
  bool serverReachable = true;
  final settled = <String>[];
  SwitchableCredits({
    required super.refs,
    required super.clock,
    required super.pending,
    required super.confirmThresholdMicro,
    super.deviceNow,
  }) : super(
         backoff: const Backoff(base: Duration(milliseconds: 1), cap: Duration(milliseconds: 2), maxAttempts: 1 << 30),
         sleep: (_) async {},
       );
  @override
  Future<SettlementResult> settle(SettlementRequest request) {
    if (!serverReachable) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    settled.add(request.requestId);
    return super.settle(request);
  }
}

void main() {
  const ws = 'p-u1';
  final now = DateTime.utc(2026, 3, 10, 12);
  late FakeFirebaseFirestore db;
  late MemoryPendingCallStore pending;
  late SwitchableCredits credits;
  late FakeModel model;
  late AiGateway gateway;
  var online = true;
  var threshold = 1 << 40;

  Future<int> balance() async =>
      (await db.doc('workspaces/$ws/balance/current').get()).data()!['availableMicro'] as int;
  Future<List<String>> ledger() async =>
      (await db.collection('workspaces/$ws/ledger').get()).docs.map((d) => d.id).toList();

  AiGateway build() => AiGateway(
    cloud: CloudClient(
      endpoint: model,
      models: () => defaultSettings.models,
      pricing: () => defaultSettings.pricing,
      rateLimitBackoff: const Backoff(base: Duration(milliseconds: 1), cap: Duration(milliseconds: 2), maxAttempts: 3),
      sleep: (_) async {},
    ),
    credits: credits,
    markers: credits,
    pricing: () => defaultSettings.pricing,
    creditsConfig: () => defaultSettings.credits,
    flag: (f) => f != Flag.maintenance,
    online: () => online,
    now: () => now,
  );

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.doc('workspaces/$ws/balance/current').set({
      'availableMicro': 10000000,
      'lastEntryId': '',
      'schemaVersion': 1,
    });
    await db.doc('config/credits').set({'maxEntryMicro': 2500000, 'dailyRequests': 100, 'dailySpendMicro': 50000000});
    pending = MemoryPendingCallStore();
    online = true;
    threshold = 1 << 40;
    credits = SwitchableCredits(
      refs: FirestoreRefs(db),
      clock: ServerClock(deviceNow: () => now),
      pending: pending,
      confirmThresholdMicro: () => threshold,
      deviceNow: () => now,
    );
    model = FakeModel();
    gateway = build();
  });

  AiRequest request({String? requestId, Flag? flag}) => AiRequest(
    role: ModelRole.tutorLlm,
    turns: const [
      PromptTurn.user([TextPart('Explain fractions')]),
    ],
    workspaceId: ws,
    actorId: 'u1',
    sessionId: 's1',
    reason: LedgerReason.tutorTurn,
    requestId: requestId,
    flag: flag,
  );

  test('a call delivers the response, then settles from the reported usage', () async {
    final outcome = await gateway.generate(request()) as AiSuccess;
    expect(outcome.response.text, 'answer');
    final result = (await outcome.settlement)!;
    // 1000 text tokens × 1.5 + 200 output tokens × 7.5 per million credits (the default config).
    expect(result.chargedMicro, 1500 + 1500);
    expect(await balance(), 10000000 - kCallCostMicro);
    expect(await ledger(), ['${outcome.requestId}:settle']);
    expect(await pending.all(), isEmpty);
  });

  test('insufficient credits refuse the call before the model is reached', () async {
    await db.doc('workspaces/$ws/balance/current').update({'availableMicro': 10});
    final outcome = await gateway.generate(request());
    expect(outcome, isA<AiFailure>().having((f) => f.error, 'error', isA<InsufficientCredits>()));
    expect((outcome as AiFailure).availableMicro, 10);
    expect(model.calls, isEmpty);
    expect(await pending.all(), isEmpty);
  });

  test('a declined cost confirmation calls nothing; an accepted one proceeds', () async {
    threshold = 0;
    expect(await gateway.generate(request(), confirm: (_) async => false), isA<AiDeclined>());
    expect(model.calls, isEmpty);
    expect(await gateway.generate(request(), confirm: (_) async => true), isA<AiSuccess>());
  });

  test('offline, a flag off or an unavailable model stop the call', () async {
    online = false;
    expect((await gateway.generate(request()) as AiFailure).error, isA<NetworkUnavailable>());
    online = true;
    expect((await gateway.generate(request(flag: Flag.maintenance)) as AiFailure).error, isA<FlagDisabled>());
    expect(model.calls, isEmpty);
  });

  test('a failure before any response charges nothing', () async {
    model.failBeforeResponse = const ModelCallException(ServerError(), countsAsFailure: true);
    expect((await gateway.generate(request()) as AiFailure).error, isA<ServerError>());
    expect(await ledger(), isEmpty);
    expect(await pending.all(), isEmpty);
  });

  test('a partial streamed response settles from the available usage', () async {
    model.breakStreamAfterFirstChunk = true;
    final events = await gateway.generateStream(request()).toList();
    expect(events.whereType<AiStreamText>().map((e) => e.text), ['Hello ']);
    final done = events.last as AiStreamDone;
    expect(done.partial, isTrue);
    expect(done.error, isA<ServerError>());
    final result = (await done.settlement)!;
    // Estimated input (17 chars -> 5 tokens) and the 6 delivered characters (2 tokens), no more.
    expect(result.chargedMicro, greaterThan(0));
    expect(result.chargedMicro, lessThan(kCallCostMicro));
    expect(await ledger(), hasLength(1));
  });

  test('a complete stream settles once from the final usage', () async {
    final events = await gateway.generateStream(request()).toList();
    expect(events.first, isA<AiStreamStarted>());
    expect((await (events.last as AiStreamDone).settlement)!.chargedMicro, kCallCostMicro);
  });

  test('retrying with the same Request_Id never charges twice', () async {
    final first = await gateway.generate(request(requestId: 'logical-1')) as AiSuccess;
    await first.settlement;
    final again = await gateway.generate(request(requestId: 'logical-1')) as AiSuccess;
    final result = (await again.settlement)!;
    expect(result.alreadySettled, isTrue);
    expect(await balance(), 10000000 - kCallCostMicro);
    expect(await ledger(), ['logical-1:settle']);
  });

  test('crash recovery settles a marker with usage and discards one without', () async {
    final base = singlePending(
      id: 'crashed',
      workspaceId: ws,
      modelId: 'gemini-4-hydrogen',
      priceVersion: 'placeholder-1',
      maxCostMicro: 100000,
      startedAt: now,
    );
    await pending.put(base.withUsage(const {'textIn': 1000}, 500));
    await pending.put(
      singlePending(
        id: 'never-answered',
        workspaceId: ws,
        modelId: 'gemini-4-hydrogen',
        priceVersion: 'placeholder-1',
        maxCostMicro: 100000,
        startedAt: now,
      ),
    );
    await build().recover(); // a new gateway, as after a restart
    expect(await ledger(), ['crashed:settle']);
    expect(await balance(), 10000000 - 500);
    expect(await pending.all(), isEmpty);
  });

  test('settlements that cannot reach the server are kept and replayed in order', () async {
    credits.serverReachable = false;
    final a = await gateway.generate(request(requestId: 'a')) as AiSuccess;
    final b = await gateway.generate(request(requestId: 'b')) as AiSuccess;
    expect(await a.settlement, isNull);
    expect(await b.settlement, isNull);
    expect((await pending.all()).map((c) => c.requestId), ['a', 'b']);
    expect(await ledger(), isEmpty);
    credits.serverReachable = true;
    await credits.drain();
    expect(credits.settled.where((id) => id == 'a' || id == 'b').toList(), ['a', 'b']);
    expect(await balance(), 10000000 - 2 * kCallCostMicro);
    expect(await pending.all(), isEmpty);
  });

  group('turn bundle', () {
    AiRequest part(LedgerReason reason, {ModelRole role = ModelRole.tutorLlm}) => AiRequest(
      role: role,
      turns: const [
        PromptTurn.user([TextPart('Explain fractions')]),
      ],
      workspaceId: ws,
      actorId: 'u1',
      sessionId: 's1',
      reason: reason,
    );
    Future<Map<String, Object?>> usageDoc() async =>
        (await db.collection('workspaces/$ws/usage').get()).docs.single.data();

    test('several calls settle once: one entry with its parts, one request counted', () async {
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1', sessionId: 's1');
      expect(await bundle.generate(part(LedgerReason.tutorTurn)), isA<AiSuccess>());
      expect(await bundle.generate(part(LedgerReason.transcription)), isA<AiSuccess>());
      expect(await bundle.generate(part(LedgerReason.tts)), isA<AiSuccess>());
      expect(await ledger(), isEmpty, reason: 'nothing is settled before the bundle closes');
      final result = (await bundle.close())!;
      expect(result.chargedMicro, 3 * kCallCostMicro);
      expect(await ledger(), ['${bundle.id}:settle']);
      expect(await balance(), 10000000 - 3 * kCallCostMicro);
      expect((await usageDoc())['requests'], 1);
      final entry = (await db.doc('workspaces/$ws/ledger/${bundle.id}:settle').get()).data()!;
      expect((entry['parts'] as List).map((p) => (p as Map)['reason']), ['tutor_turn', 'transcription', 'tts']);
      expect(await pending.all(), isEmpty);
    });

    test('a failed call adds nothing, and a bundle without a response charges nothing', () async {
      model.failBeforeResponse = const ModelCallException(ServerError(), countsAsFailure: true);
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1');
      expect(await bundle.generate(part(LedgerReason.tutorTurn)), isA<AiFailure>());
      expect(await bundle.close(), isNull);
      expect(await ledger(), isEmpty);
      expect(await pending.all(), isEmpty);
    });

    test('a failed call does not stop the others from being charged', () async {
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1');
      await bundle.generate(part(LedgerReason.tutorTurn));
      model.failBeforeResponse = const ModelCallException(ServerError(), countsAsFailure: true);
      expect(await bundle.generate(part(LedgerReason.tts)), isA<AiFailure>());
      expect((await bundle.close())!.chargedMicro, kCallCostMicro);
      final entry = (await db.doc('workspaces/$ws/ledger/${bundle.id}:settle').get()).data()!;
      expect(entry['parts'], hasLength(1));
    });

    test('a closed bundle takes no more calls', () async {
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1');
      await bundle.generate(part(LedgerReason.tutorTurn));
      await bundle.close();
      expect((await bundle.generate(part(LedgerReason.tts)) as AiFailure).error, isA<Unknown>());
      expect(model.calls, hasLength(1));
    });

    test('an open bundle is left alone by the replay, and a crash settles its finished parts', () async {
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1');
      await bundle.generate(part(LedgerReason.tutorTurn));
      await credits.drain();
      expect(await ledger(), isEmpty);
      // A restart: a new credit service knows no open bundle, and the marker holds one finished part.
      credits = SwitchableCredits(
        refs: FirestoreRefs(db),
        clock: ServerClock(deviceNow: () => now),
        pending: pending,
        confirmThresholdMicro: () => threshold,
        deviceNow: () => now,
      );
      await build().recover();
      expect(await ledger(), ['${bundle.id}:settle']);
    });

    test('close waits for a call that is still running', () async {
      final release = Completer<void>();
      model.hold = release.future;
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1');
      final call = bundle.generate(part(LedgerReason.tutorTurn));
      await Future<void>.delayed(Duration.zero);
      final closing = bundle.close();
      release.complete();
      expect(await call, isA<AiSuccess>());
      expect((await closing)!.chargedMicro, kCallCostMicro);
    });

    test('a call that outlives the close wait is settled on its own', () async {
      final release = Completer<void>();
      model.hold = release.future;
      final bundle = gateway.openBundle(workspaceId: ws, actorId: 'u1', closeWait: const Duration(milliseconds: 20));
      final call = bundle.generate(part(LedgerReason.transcription));
      await Future<void>.delayed(Duration.zero);
      expect(await bundle.close(), isNull);
      release.complete();
      expect(await call, isA<AiSuccess>());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await ledger(), ['${bundle.id}~0:settle']);
    });
  });

  group('hybrid calls', () {
    AiRequest companion() => AiRequest(
      role: ModelRole.companionLlm,
      turns: const [
        PromptTurn.user([TextPart('Summarize this text')]),
      ],
      workspaceId: ws,
      actorId: 'u1',
      reason: LedgerReason.companionSummarize,
    );

    test('the call gets the registry model of the role as its cloud model', () async {
      String? cloud;
      await gateway.generateHybrid(companion(), (entry) async {
        cloud = entry.modelId;
        return const HybridResponse(text: 'x', source: InferenceSource.onDevice);
      });
      expect(cloud, defaultSettings.models.roles[ModelRole.companionLlm]!.modelId);
    });

    test('an on-device answer charges nothing and leaves no marker', () async {
      final outcome = await gateway.generateHybrid(
        companion(),
        (_) async => const HybridResponse(text: 'device', source: InferenceSource.onDevice),
      ) as AiSuccess;
      expect(outcome.response.onDevice, isTrue);
      expect(await outcome.settlement, isNull);
      expect(await ledger(), isEmpty);
      expect(await balance(), 10000000);
      expect(await pending.all(), isEmpty);
    });

    test('a cloud answer is settled from its usage', () async {
      final outcome = await gateway.generateHybrid(
        companion(),
        (_) async => const HybridResponse(
          text: 'cloud',
          source: InferenceSource.inCloud,
          usage: ModelUsage(prompt: {Modality.text: 1000}, candidates: {Modality.text: 200}),
        ),
      ) as AiSuccess;
      expect(outcome.response.onDevice, isFalse);
      final result = (await outcome.settlement)!;
      expect(result.chargedMicro, greaterThan(0));
      expect(await ledger(), ['${outcome.requestId}:settle']);
    });

    test('a cloud answer without usage is billed from an estimate, never for free', () async {
      final outcome = await gateway.generateHybrid(
        companion(),
        (_) async => const HybridResponse(text: 'cloud answer text', source: InferenceSource.inCloud),
      ) as AiSuccess;
      expect((await outcome.settlement)!.chargedMicro, greaterThan(0));
    });

    test('the check runs at the cloud price before the call', () async {
      await db.doc('workspaces/$ws/balance/current').update({'availableMicro': 10});
      var called = false;
      final outcome = await gateway.generateHybrid(companion(), (_) async {
        called = true;
        return const HybridResponse(text: 'x', source: InferenceSource.onDevice);
      });
      expect((outcome as AiFailure).error, isA<InsufficientCredits>());
      expect(called, isFalse);
    });

    test('a failed call charges nothing; a cancel is passed on', () async {
      final failed = await gateway.generateHybrid(
        companion(),
        (_) async => throw const HybridException(HybridFailure('model_error')),
      );
      expect((failed as AiFailure).error, isA<ServerError>());
      final timedOut = await gateway.generateHybrid(
        companion(),
        (_) async => throw const HybridException(HybridFailure(kHybridTimeout)),
      );
      expect((timedOut as AiFailure).error, isA<Timeout>());
      await expectLater(
        gateway.generateHybrid(companion(), (_) async => throw const HybridException(HybridFailure(kHybridCancelled))),
        throwsA(isA<HybridException>()),
      );
      expect(await ledger(), isEmpty);
      expect(await pending.all(), isEmpty);
    });
  });
}
