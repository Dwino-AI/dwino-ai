// Self_Test of Local_TTS (Requirement 32.8, 32.9): one fixed phrase, streamed. Passes when the audio is audible,
// not constant and about as long as the phrase takes to say.
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';

/// The fixed phrase.
const String kLocalTtsTestPhrase = 'Hello, this is a short test of the voice.';

/// What the phrase takes to say at a natural pace, in seconds (the judge accepts 0.5 to 2 times this).
const double kLocalTtsTestSeconds = 2.8;

class LocalTtsSelfTest extends SelfTestCase {
  final Future<({Float32List samples, int sampleRate})> Function(String text) synthesize;
  final double rmsFloor;
  final double minRatio;
  final double maxRatio;

  /// Clears the cached voice and its open failure.
  final Future<void> Function()? onReset;
  LocalTtsSelfTest({
    required this.synthesize,
    required this.rmsFloor,
    required this.minRatio,
    required this.maxRatio,
    this.onReset,
  });

  @override
  bool get needsModel => true;

  @override
  Future<void> reset() async => onReset?.call();

  @override
  Feature get feature => Feature.localTts;

  /// Includes loading the voice model and synthesizing about 3 s of audio.
  @override
  Duration get timeout => const Duration(seconds: 30);

  @override
  Future<Verdict> run() async {
    final audio = await synthesize(kLocalTtsTestPhrase);
    return SelfTestJudges.audio(
      audio.samples,
      sampleRate: audio.sampleRate,
      expectedSeconds: kLocalTtsTestSeconds,
      rmsFloor: rmsFloor,
      minRatio: minRatio,
      maxRatio: maxRatio,
    );
  }
}
