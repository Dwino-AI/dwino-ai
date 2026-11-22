// Runs in a browser: flutter test --platform chrome test/features/tutor/capture/web_encoder_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder_web.dart';
import 'package:flutter_test/flutter_test.dart';

Future<bool> _supported() async {
  if (!globalContext.has('VideoEncoder')) return false;
  final video = globalContext['VideoEncoder']! as JSObject;
  final result = await video
      .callMethod<JSPromise<JSObject>>(
        'isConfigSupported'.toJS,
        {'codec': 'avc1.42001f', 'width': 480, 'height': 360}.jsify(),
      )
      .toDart;
  return (result['supported'] as JSBoolean).toDart;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('encodes frames and audio to a valid MP4 with H.264 and Opus', () async {
    if (!await _supported()) {
      markTestSkipped('this browser has no H.264 WebCodecs encoder');
      return;
    }
    final encoder = WebTurnVideoEncoder();
    const tier = EncoderTierSpec.t2;
    await encoder.setup(tier);
    final frame = Uint8List(tier.frameBytes);
    for (var i = 0; i < frame.length; i += 4) {
      frame[i] = (i ~/ 4) % 251;
      frame[i + 3] = 255;
    }
    for (var s = 0; s < 3; s++) {
      await encoder.appendVideoFrame(frame);
      await encoder.appendAudioFrame(Uint8List(TurnAudioFormat.bytesPerSecond));
    }
    final mp4 = await encoder.finish();
    expect(SelfTestJudges.mp4(mp4).passed, isTrue);
    final text = String.fromCharCodes(mp4);
    expect(text, contains('avc1'));
    expect(text, contains('Opus'));
    expect(() => encoder.appendVideoFrame(frame), throwsStateError);
  });

  test('rejects wrong frame sizes', () async {
    if (!await _supported()) return;
    final encoder = WebTurnVideoEncoder();
    await encoder.setup(EncoderTierSpec.t2);
    expect(() => encoder.appendVideoFrame(Uint8List(5)), throwsArgumentError);
    expect(() => encoder.appendAudioFrame(Uint8List(5)), throwsArgumentError);
    await encoder.abort();
  });
}
