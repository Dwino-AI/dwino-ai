import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/features/tutor/voice/silero_input.dart';
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';

/// The highest probability the model gives over all windows of [samples] (a fresh state per clip).
Future<double> peakSpeechProbability(VadModel model, Float32List samples) async {
  await model.reset();
  var peak = 0.0;
  final window = Float32List(SileroInput.windowSize);
  for (var i = 0; i + window.length <= samples.length; i += window.length) {
    window.setRange(0, window.length, samples, i);
    peak = math.max(peak, await model.probability(window));
  }
  return peak;
}

/// Very quiet noise at about -60 dB, so the silence clip is not digital zero.
Float32List quietNoise(int length, {int seed = 7}) {
  final random = math.Random(seed);
  return Float32List.fromList([for (var i = 0; i < length; i++) (random.nextDouble() - 0.5) * 0.002]);
}

/// Self_Test of the VAD (Requirement 32.8): a bundled speech clip against a silence clip. Passes when the model
/// separates them by the configured margin.
class VadSelfTest extends SelfTestCase {
  final Future<VadModel> Function() openModel;
  final Future<void> Function() closeModel;
  final Future<Float32List> Function() speechClip;
  final double separation;

  VadSelfTest({required this.openModel, required this.closeModel, required this.speechClip, required this.separation});

  /// The model is a Model_Pack file: the test runs once it is downloaded and verified.
  @override
  bool get needsModel => true;

  @override
  Feature get feature => Feature.vad;

  @override
  Future<Verdict> run() async {
    final model = await openModel();
    try {
      final speech = await peakSpeechProbability(model, await speechClip());
      final silence = await peakSpeechProbability(model, quietNoise(16000 * 2));
      return SelfTestJudges.vad(speech, silence, separation: separation);
    } finally {
      await closeModel();
    }
  }
}
