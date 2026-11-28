import 'package:flutter/foundation.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/features/session/processing/processing_types.dart';
import 'package:dwino_ai/features/tutor/speech/speech_engine_selection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Requirement 31.13: where a model runs, as displayed. Pure logic only.

SpeechEngineInputs _inputs({
  bool localAvailable = true,
  bool localCoversLocale = true,
  bool localEnabled = true,
  bool cloudAvailable = true,
  bool cloudAffordable = true,
}) => SpeechEngineInputs(
  localAvailable: localAvailable,
  localCoversLocale: localCoversLocale,
  localEnabled: localEnabled,
  cloudAvailable: cloudAvailable,
  cloudAffordable: cloudAffordable,
);

ProcessingJob _job(String id) =>
    ProcessingJob(sessionId: id, workspaceId: 'w', title: 't');

void main() {
  group('expectedVariantOf', () {
    test('is on device only when the Student prefers it and it is ready', () {
      expect(
        expectedVariantOf(prefersDevice: true, deviceReady: true),
        ModelVariant.onDevice,
      );
      expect(
        expectedVariantOf(prefersDevice: true, deviceReady: false),
        ModelVariant.cloud,
      );
      expect(
        expectedVariantOf(prefersDevice: false, deviceReady: true),
        ModelVariant.cloud,
      );
      expect(
        expectedVariantOf(prefersDevice: false, deviceReady: false),
        ModelVariant.cloud,
      );
    });
  });

  group('producedVariant', () {
    test('reads the variant from the response, null when unknown', () {
      expect(producedVariant(ProducedBy.onDevice), ModelVariant.onDevice);
      expect(producedVariant(ProducedBy.cloud), ModelVariant.cloud);
      expect(producedVariant(ProducedBy.unknown), isNull);
    });

    test('can differ from the expected variant (on-device expected, cloud answered)', () {
      final expected = expectedVariantOf(
        prefersDevice: true,
        deviceReady: true,
      );
      final produced = producedVariant(ProducedBy.cloud);
      expect(expected, ModelVariant.onDevice);
      expect(produced, ModelVariant.cloud);
      expect(produced, isNot(expected));
    });

    test('isOnDevice', () {
      expect(ModelVariant.onDevice.isOnDevice, isTrue);
      expect(ModelVariant.cloud.isOnDevice, isFalse);
    });
  });

  group('voiceVariantOf', () {
    test('maps each speech engine', () {
      expect(voiceVariantOf(SpeechEngine.local), ModelVariant.onDevice);
      expect(voiceVariantOf(SpeechEngine.cloud), ModelVariant.cloud);
      expect(voiceVariantOf(SpeechEngine.captionsOnly), isNull);
    });

    test('follows the engine through a runtime fallback', () {
      ModelVariant? now(SpeechEngineInputs i) =>
          voiceVariantOf(selectSpeechEngine(i));

      // Local voice speaks first.
      expect(now(_inputs()), ModelVariant.onDevice);
      // Local stops being usable (Self_Test demoted it): the cloud takes over.
      expect(now(_inputs(localAvailable: false)), ModelVariant.cloud);
      // The balance runs out too: captions only, no variant shown.
      expect(
        now(_inputs(localAvailable: false, cloudAffordable: false)),
        isNull,
      );
      // The cloud cannot be used but the user had local off: local still speaks (Requirement 13.8).
      expect(
        now(_inputs(localEnabled: false, cloudAvailable: false)),
        ModelVariant.onDevice,
      );
      // The language is not covered by local: cloud.
      expect(now(_inputs(localCoversLocale: false)), ModelVariant.cloud);
    });

    test('a listener sees the sequence the runtime notifier would publish', () {
      final notifier = ValueNotifier<ModelVariant?>(null);
      final seen = <ModelVariant?>[];
      notifier.addListener(() => seen.add(notifier.value));
      for (final i in [
        _inputs(),
        _inputs(localAvailable: false),
        _inputs(localAvailable: false, cloudAvailable: false),
        _inputs(),
      ]) {
        notifier.value = voiceVariantOf(selectSpeechEngine(i));
      }
      expect(seen, [
        ModelVariant.onDevice,
        ModelVariant.cloud,
        null,
        ModelVariant.onDevice,
      ]);
    });
  });

  group('ProcessingQueue.setProduced', () {
    test('records the variant on the running job only', () {
      final q = ProcessingQueue()
        ..enqueue(_job('a'))
        ..enqueue(_job('b'));
      q.startNext();
      expect(q.running!.produced, isNull);

      q.setProduced('b', ModelVariant.cloud); // not running: ignored
      expect(q.running!.produced, isNull);
      expect(q.waiting.single.produced, isNull);

      q.setProduced('a', ModelVariant.onDevice);
      expect(q.running!.produced, ModelVariant.onDevice);
      q.setProduced('a', ModelVariant.cloud); // the last answer wins
      expect(q.running!.produced, ModelVariant.cloud);
    });

    test(
      'is kept when the stage advances and starts empty for the next job',
      () {
        final q = ProcessingQueue()
          ..enqueue(_job('a'))
          ..enqueue(_job('b'));
        q.startNext();
        q.setProduced('a', ModelVariant.onDevice);
        q.advance('a', ProcessingStage.indexing);
        expect(q.running!.produced, ModelVariant.onDevice);

        q.finish('a', const ProcessingProcessed());
        q.startNext();
        expect(q.running!.sessionId, 'b');
        expect(q.running!.produced, isNull);
      },
    );

    test('does nothing when no job runs', () {
      final q = ProcessingQueue()..enqueue(_job('a'));
      q.setProduced('a', ModelVariant.cloud);
      expect(q.running, isNull);
      expect(q.waiting.single.produced, isNull);
    });
  });

  group('expectedModelVariantProvider', () {
    Future<ModelVariant> read({
      required HybridStatus status,
      required bool flag,
      required InferencePreference preference,
    }) async {
      final c = ProviderContainer(
        overrides: [
          hybridStatusProvider.overrideWithValue(AsyncData(status)),
          flagEnabledProvider(Flag.hybridInference).overrideWithValue(flag),
          inferencePreferenceProvider.overrideWithValue(preference),
        ],
      );
      addTearDown(c.dispose);
      return c.read(expectedModelVariantProvider);
    }

    test('is on device when the flag is on, the preference asks for it and the model is ready', () async {
      expect(
        await read(
          status: const HybridReady(),
          flag: true,
          preference: InferencePreference.onDeviceWithCloudFallback,
        ),
        ModelVariant.onDevice,
      );
    });

    test('is cloud when the flag is off, the preference is cloud only or the model is not ready', () async {
      const pref = InferencePreference.onDeviceWithCloudFallback;
      expect(
        await read(status: const HybridReady(), flag: false, preference: pref),
        ModelVariant.cloud,
      );
      expect(
        await read(
          status: const HybridReady(),
          flag: true,
          preference: InferencePreference.cloudOnly,
        ),
        ModelVariant.cloud,
      );
      expect(
        await read(
          status: const HybridDownloadable(),
          flag: true,
          preference: pref,
        ),
        ModelVariant.cloud,
      );
      expect(
        await read(status: const HybridUnknown(), flag: true, preference: pref),
        ModelVariant.cloud,
      );
    });
  });
}
