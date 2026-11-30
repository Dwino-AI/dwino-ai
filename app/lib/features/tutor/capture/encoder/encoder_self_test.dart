// Self_Test of the turn video encoder: two frames and one second of audio must give a valid MP4
// (Requirement 32.8, 32.9). On failure turns are sent audio-only (Requirement 23.6, 32.10).
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';

class EncoderSelfTest extends SelfTestCase {
  final TurnVideoEncoder Function() create;
  EncoderSelfTest(this.create);

  @override
  Feature get feature => Feature.videoEncoder;

  @override
  Future<Verdict> run() async {
    final encoder = create();
    try {
      // Shorter than the runner's timeout, so a stuck native encoder is aborted (and its singleton freed) before the
      // runner gives up on the test.
      return await _run(encoder).timeout(_timeout);
    } on TimeoutException {
      await encoder.abort();
      rethrow;
    }
  }

  static const _timeout = Duration(seconds: 7);

  Future<Verdict> _run(TurnVideoEncoder encoder) async {
    const tier = EncoderTierSpec.t2; // the smallest frames keep the test cheap
    try {
      await encoder.setup(tier);
      final frame = Uint8List(tier.frameBytes);
      for (var i = 0; i < frame.length; i += 4) {
        frame[i] = (i ~/ 4) % 256; // a gradient, so the encoder has content
        frame[i + 3] = 255;
      }
      await encoder.appendVideoFrame(frame);
      await encoder.appendAudioFrame(_tone());
      await encoder.appendVideoFrame(frame);
      return SelfTestJudges.mp4(await encoder.finish());
    } on EncoderException catch (e) {
      await encoder.abort();
      return Verdict.fail(e.code);
    } on Object {
      await encoder.abort();
      rethrow;
    }
  }

  /// One second of a 440 Hz square wave at low volume.
  static Uint8List _tone() {
    final pcm = ByteData(TurnAudioFormat.bytesPerSecond);
    for (var i = 0; i < TurnAudioFormat.sampleRate; i++) {
      pcm.setInt16(i * 2, (i ~/ 18).isEven ? 2000 : -2000, Endian.little);
    }
    return pcm.buffer.asUint8List();
  }
}
