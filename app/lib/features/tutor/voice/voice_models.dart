import 'dart:typed_data';

import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/utils/wav.dart';
import 'package:dwino_ai/features/tutor/voice/vad_self_test.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/utils/idle_resource.dart';
import 'package:dwino_ai/features/tutor/voice/onnx/onnx_loader.dart';
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';
import 'package:dwino_ai/features/tutor/voice/turn_detector_self_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/features/tutor/voice/voice_models.g.dart';

/// Id of the VAD file in the Remote_Config manifest.
const String kVadFileId = 'silero_vad.onnx';

/// The VAD session: one per app run, created when the first voice session starts and released 60 s after the last
/// one closes (Requirement 40.8). Callers `acquire` on open and `release` on close.
@Riverpod(keepAlive: true)
IdleResource<VadModel> vadResource(Ref ref) {
  final resource = IdleResource<VadModel>(
    create: () async {
      final store = await ref.read(modelFileStoreProvider.future);
      return SileroOnnxModel.create(await openOnnxSession(store, kVadFileId));
    },
    dispose: (model) => model.dispose(),
  );
  ref.onDispose(resource.disposeNow);
  return resource;
}

/// Id of the Turn_Detector file in the Remote_Config manifest.
const String kTurnDetectorFileId = 'smart-turn-v3.2-int8.onnx';

/// The Turn_Detector session, with the same lifetime rules as the VAD.
@Riverpod(keepAlive: true)
IdleResource<TurnDetector> turnDetectorResource(Ref ref) {
  final resource = IdleResource<TurnDetector>(
    create: () async {
      final store = await ref.read(modelFileStoreProvider.future);
      return SmartTurnOnnx.create(await openOnnxSession(store, kTurnDetectorFileId));
    },
    dispose: (detector) => detector.dispose(),
  );
  ref.onDispose(resource.disposeNow);
  return resource;
}

/// A fresh gate from the Remote_Config thresholds.
@riverpod
VadThresholdsView vadThresholds(Ref ref) {
  final v = ref.watch(thresholdsConfigProvider.select((t) => t.vad));
  return VadThresholdsView(v.threshold, v.minSpeechMs, v.minSilenceMs);
}

class VadThresholdsView {
  final double threshold;
  final int minSpeechMs;
  final int minSilenceMs;
  const VadThresholdsView(this.threshold, this.minSpeechMs, this.minSilenceMs);
}

/// The bundled speech clip of the Self_Tests: 16 kHz mono, so no resampling is needed.
Future<Float32List> loadSelfTestSpeech() async {
  final data = await rootBundle.load('assets/selftest/speech_16k.wav');
  return WavAudio.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)).samples;
}

/// Self_Tests of the voice features (Requirement 32.8). Each needs the Model_Pack; without it the case throws, which
/// leaves the feature unverified and is not cached, and the test runs again once the pack is ready.
@Riverpod(keepAlive: true)
List<SelfTestCase> voiceSelfTests(Ref ref) {
  final vad = _DetachedLease(ref.watch(vadResourceProvider));
  final detector = _DetachedLease(ref.watch(turnDetectorResourceProvider));
  return [
    VadSelfTest(
      openModel: vad.open,
      closeModel: vad.close,
      speechClip: loadSelfTestSpeech,
      separation: ref.watch(thresholdsConfigProvider.select((t) => t.selfTest.speechSilenceSeparation)),
    ),
    TurnDetectorSelfTest(openModel: detector.open, closeModel: detector.close, sample: loadSelfTestSpeech),
  ];
}

/// The model of one Self_Test. A test never runs on the session a live voice session uses: both would run the same
/// ONNX session at once, and the VAD keeps recurrent state that the test resets and replaces, so the test errors or
/// times out ("could not verify") and the live pipeline fails too. The test opens its own instance and hands it to
/// the shared resource afterwards when that has none, so a session that starts next still finds the model warm.
class _DetachedLease<T> {
  final IdleResource<T> _resource;
  T? _value;
  _DetachedLease(this._resource);

  Future<T> open() async => _value = await _resource.createDetached();

  Future<void> close() async {
    final value = _value;
    _value = null;
    if (value != null) await _resource.adoptOrDispose(value);
  }
}
