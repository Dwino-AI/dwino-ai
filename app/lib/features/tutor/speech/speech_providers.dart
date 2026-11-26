import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:dwino_ai/core/models/model_handle.dart';
import 'package:dwino_ai/core/models/model_manifest.dart' show kPhononModelId;
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/features/tutor/speech/local_speech.dart';
import 'package:dwino_ai/features/tutor/speech/local_tts_self_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:mediapipe_audio/mediapipe_audio.dart' show TextToSpeech;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/features/tutor/speech/speech_providers.g.dart';

/// Id of the Local_TTS voice pack in the Remote_Config manifest.
const String kPhononFileId = kPhononModelId;

/// Opens Phonon from the model store, or from the package's own copy when the store keeps files in memory (web).
/// Throws when the voice pack is not installed: nothing is downloaded here, only an explicit user action does that.
@Riverpod(keepAlive: true)
Future<TextToSpeech> Function() localTtsOpener(Ref ref) => () async {
  if (kIsWeb) {
    final controller = ref.read(devicePreferencesControllerProvider.notifier);
    await clearLegacyPackageCache(
      alreadyCleared: ref.read(devicePreferencesControllerProvider).legacyPackageModelCacheCleared,
      markCleared: controller.markLegacyPackageModelCacheCleared,
    );
  }
  final store = await ref.read(modelFileStoreProvider.future);
  if (await store.hasFile(kPhononFileId)) {
    final handle = await openModel(store, kPhononFileId);
    try {
      return await openPhonon(modelPath: handle.location);
    } on SelfTestFailure {
      rethrow;
    } catch (e, s) {
      AppLog.error(LogCode.localTtsOpenFailed, error: e, stackTrace: s);
      throw SelfTestFailure('open_failed', cause: e);
    } finally {
      await handle.release();
    }
  }
  throw StateError('local_tts_not_installed');
};

/// The Local_TTS Self_Test. It needs the voice pack: the controller skips it until the pack is installed.
@Riverpod(keepAlive: true)
List<SelfTestCase> speechSelfTests(Ref ref) {
  final open = ref.watch(localTtsOpenerProvider);
  final thresholds = ref.watch(thresholdsConfigProvider.select((t) => t.selfTest));
  final voice = PhononSpeech(open: open, voiceId: kLocalTtsVoices['en']!);
  ref.onDispose(voice.dispose);
  return [
    LocalTtsSelfTest(
      synthesize: voice.samplesOf,
      onReset: voice.reset,
      rmsFloor: thresholds.silenceRmsFloor,
      minRatio: thresholds.durationRatioMin,
      maxRatio: thresholds.durationRatioMax,
    ),
  ];
}
