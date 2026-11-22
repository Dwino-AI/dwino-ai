import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

import '../../helpers/fake_hybrid_bridge.dart';

const ModelEntry _cloud = ModelEntry(
  modelId: 'cloud-model',
  enabled: true,
  maxOutputTokens: 512,
  timeoutMs: 20000,
  fallbackRole: null,
  inputModalities: {Modality.text},
  streaming: false,
);

void main() {
  group('run', () {
    late FakeHybridBridge bridge;
    late List<AiRequest> hybridRequests;
    late List<AiRequest> cloudRequests;
    var preference = InferencePreference.onDeviceWithCloudFallback;
    var flag = true;
    var selfTestFailed = false;
    AppError? checkFails;
    var failures = 0;
    var successes = 0;

    // Stands in for the gateway: checks first, then bills from the source, as `AiGateway.generateHybrid` does.
    Future<AiOutcome> generateHybrid(AiRequest r, HybridCall call, {CostConfirmation? confirm}) async {
      hybridRequests.add(r);
      final fail = checkFails;
      if (fail != null) return AiFailure(fail);
      try {
        final a = await call(_cloud);
        return AiSuccess(
          ModelResponse(
            text: a.text,
            modelId: _cloud.modelId,
            servedRole: r.role,
            usage: a.usage ?? const ModelUsage(),
            onDevice: a.source == InferenceSource.onDevice,
          ),
          requestId: 'q',
          maxCostMicro: 5,
          settlement: Future.value(null),
        );
      } on HybridException catch (e) {
        if (e.code == kHybridCancelled) rethrow;
        return const AiFailure(ServerError());
      }
    }

    Future<AiOutcome> generateCloud(AiRequest r, {CostConfirmation? confirm}) async {
      cloudRequests.add(r);
      return AiSuccess(
        ModelResponse(text: 'client answer', modelId: 'm', servedRole: r.role, usage: const ModelUsage()),
        requestId: 'q',
        maxCostMicro: 5,
        settlement: Future.value(null),
      );
    }

    InferenceRouter router() => InferenceRouter(
      bridge: bridge,
      generateHybrid: generateHybrid,
      generateCloud: generateCloud,
      preference: () => preference,
      hybridFlag: () => flag,
      selfTestFailed: () => selfTestFailed,
      onDeviceFailure: () => failures++,
      onDeviceSuccess: () => successes++,
    );

    InferenceJob job({
      InferenceTask task = InferenceTask.companionSummarize,
      Map<String, Object?>? schema,
      bool Function(String)? accept,
    }) => InferenceJob(
      task: task,
      prompt: 'Summarize this.',
      systemInstruction: 'You summarize.',
      workspaceId: 'p-u',
      actorId: 'u',
      responseSchema: schema,
      accept: accept,
    );

    setUp(() {
      bridge = FakeHybridBridge();
      hybridRequests = [];
      cloudRequests = [];
      preference = InferencePreference.onDeviceWithCloudFallback;
      flag = true;
      selfTestFailed = false;
      checkFails = null;
      failures = 0;
      successes = 0;
    });

    test('a ready model answers on the device: prefer_on_device, the registry model, free', () async {
      final r = await router().run(job()) as InferenceDone;
      expect(r.producedBy, ProducedBy.onDevice);
      expect(r.settlement, isNull);
      final sent = bridge.requests.single;
      expect(sent.mode, HybridMode.preferOnDevice);
      expect(sent.cloudModel, 'cloud-model');
      expect(sent.maxOutputTokens, 512);
      expect(sent.prompt, startsWith('You summarize.\n\nSummarize this.'));
      expect(successes, 1);
      expect(cloudRequests, isEmpty);
    });

    test('a model that is not ready still goes through the SDK, which answers from the cloud, billed', () async {
      bridge.setStatus(const HybridDownloadable());
      final r = await router().run(job()) as InferenceDone;
      expect(r.producedBy, ProducedBy.cloud);
      expect(r.modelId, 'cloud-model');
      expect(r.settlement, isNotNull);
      expect(bridge.requests.single.mode, HybridMode.preferOnDevice);
    });

    test('cloud_only, the flag off or a failed Self_Test ask the SDK for the cloud only', () async {
      for (final setup in <void Function()>[
        () => preference = InferencePreference.cloudOnly,
        () => flag = false,
        () => selfTestFailed = true,
      ]) {
        preference = InferencePreference.onDeviceWithCloudFallback;
        flag = true;
        selfTestFailed = false;
        setup();
        bridge.requests.clear();
        final r = await router().run(job()) as InferenceDone;
        expect(r.producedBy, ProducedBy.cloud);
        expect(bridge.requests.single.mode, HybridMode.onlyInCloud);
      }
    });

    test('the calls of a Tutor turn and platforms without the SDK use the cloud client', () async {
      for (final task in [InferenceTask.tutorTurn, InferenceTask.transcription]) {
        await router().run(job(task: task));
      }
      bridge = FakeHybridBridge(available: false);
      await router().run(job());
      expect(bridge.requests, isEmpty);
      expect(cloudRequests.map((r) => r.role), [
        ModelRole.tutorLlm,
        ModelRole.transcriptionLlm,
        ModelRole.companionLlm,
      ]);
    });

    test('a summary goes through the hybrid path with its own role and reason', () async {
      await router().run(job(task: InferenceTask.summary));
      expect(hybridRequests.single.role, ModelRole.summaryLlm);
      expect(hybridRequests.single.reason, LedgerReason.summary);
    });

    test('no credits, a daily cap or offline: a ready model answers on the device only, for free', () async {
      for (final error in <AppError>[
        const InsufficientCredits(requiredMicro: 9, availableMicro: 0),
        DailyCapReached(resetAt: DateTime.utc(2026)),
        const NetworkUnavailable(),
      ]) {
        checkFails = error;
        bridge.requests.clear();
        final r = await router().run(job()) as InferenceDone;
        expect(r.producedBy, ProducedBy.onDevice);
        expect(r.settlement, isNull);
        expect(bridge.requests.single.mode, HybridMode.onlyOnDevice);
        expect(bridge.requests.single.cloudModel, isNull);
      }
    });

    test('a failed check without a ready model, or with cloud_only, is passed on', () async {
      checkFails = const InsufficientCredits(requiredMicro: 9, availableMicro: 0);
      bridge.setStatus(const HybridDownloadable());
      expect((await router().run(job()) as InferenceFailed).error, isA<InsufficientCredits>());
      bridge.setStatus(const HybridReady());
      preference = InferencePreference.cloudOnly;
      expect(await router().run(job()), isA<InferenceFailed>());
      expect(bridge.requests, isEmpty);
    });

    test('a kill switch is not bypassed by the device', () async {
      checkFails = const FlagDisabled('summarize');
      expect((await router().run(job()) as InferenceFailed).error, isA<FlagDisabled>());
      expect(bridge.requests, isEmpty);
    });

    test('an unusable on-device answer is asked again in the cloud only, billed', () async {
      for (final (answer, j) in <(String, InferenceJob)>[
        ('   ', job()),
        ('nope', job(accept: (t) => t.startsWith('ok'))),
        ('not json', job(schema: {'type': 'object'})),
      ]) {
        bridge.answer = (r) => r.mode == HybridMode.onlyInCloud
            ? FakeHybridBridge.cloudAnswer('{"ok": 1}')
            : HybridResponse(text: answer, source: InferenceSource.onDevice);
        bridge.requests.clear();
        final r = await router().run(j) as InferenceDone;
        expect(r.producedBy, ProducedBy.cloud, reason: answer);
        expect(bridge.requests.map((q) => q.mode), [HybridMode.preferOnDevice, HybridMode.onlyInCloud]);
      }
      expect(failures, 3);
    });

    test('a JSON answer in a code fence is accepted from the device', () async {
      bridge.answer = (_) => const HybridResponse(text: '```json\n{"a": 1}\n```', source: InferenceSource.onDevice);
      final r = await router().run(job(schema: {'type': 'object'})) as InferenceDone;
      expect(r.producedBy, ProducedBy.onDevice);
      expect(bridge.requests.single.prompt, contains('{"type":"object"}'));
    });

    test('a cancel is passed on and starts nothing else', () async {
      bridge.answer = (_) => throw const HybridException(HybridFailure(kHybridCancelled));
      await expectLater(router().run(job()), throwsA(isA<HybridException>()));
      expect(bridge.requests, hasLength(1));
      expect(failures, 0);
    });

    test('a declined cost is passed on; cloud speech is not run here', () async {
      Future<AiOutcome> declined(AiRequest r, HybridCall c, {CostConfirmation? confirm}) async => const AiDeclined(7);
      final r = InferenceRouter(
        bridge: bridge,
        generateHybrid: declined,
        generateCloud: generateCloud,
        preference: () => preference,
        hybridFlag: () => flag,
      );
      expect(await r.run(job()), isA<InferenceDeclined>());
      expect(() => r.run(job(task: InferenceTask.cloudSpeech)), throwsArgumentError);
    });
  });
}
