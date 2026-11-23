import 'package:dwino_ai/core/capability/self_test_runner.dart';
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
  final store = await ref.read(modelFileStoreProvider.future);
  if (await store.hasFile(kPhononFileId)) {
    final path = await store.pathOf(kPhononFileId);
    if (path != null) return openPhonon(modelPath: path);
  }
  if (await phononInstalled()) return openPhonon();
  throw StateError('local_tts_not_installed');
};

/// The Local_TTS Self_Test. Without the voice pack the case throws, which leaves Local_TTS unverified and uncached;
/// it runs again once the pack is installed.
@Riverpod(keepAlive: true)
List<SelfTestCase> speechSelfTests(Ref ref) {
  final open = ref.watch(localTtsOpenerProvider);
  final thresholds = ref.watch(thresholdsConfigProvider.select((t) => t.selfTest));
  final voice = PhononSpeech(open: open, voiceId: kLocalTtsVoices['en']!);
  ref.onDispose(voice.dispose);
  return [
    LocalTtsSelfTest(
      synthesize: voice.samplesOf,
      rmsFloor: thresholds.silenceRmsFloor,
      minRatio: thresholds.durationRatioMin,
      maxRatio: thresholds.durationRatioMax,
    ),
  ];
}
