import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/encoder_self_test.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder_stub.dart';
import 'package:flutter_test/flutter_test.dart';

/// Writes a minimal valid MP4 (ftyp, moov, mdat) once it has received frames.
class _FakeEncoder implements TurnVideoEncoder {
  final bool valid;
  int frames = 0;
  bool aborted = false;
  _FakeEncoder({this.valid = true});

  @override
  Future<void> setup(EncoderTierSpec tier) async {}
  @override
  Future<void> appendVideoFrame(Uint8List rgba) async => frames++;
  @override
  Future<void> appendAudioFrame(Uint8List pcm) async {}
  @override
  Future<Uint8List> finish() async {
    Uint8List box(String type, int payload) {
      final b = ByteData(8 + payload)..setUint32(0, 8 + payload);
      for (var i = 0; i < 4; i++) {
        b.setUint8(4 + i, type.codeUnitAt(i));
      }
      return b.buffer.asUint8List();
    }

    return valid ? Uint8List.fromList([...box('ftyp', 8), ...box('moov', 8), ...box('mdat', 4)]) : Uint8List(0);
  }

  @override
  Future<void> abort() async => aborted = true;
}

void main() {
  group('EncoderSelfTest', () {
    test('passes on a valid MP4 after two frames', () async {
      final encoder = _FakeEncoder();
      final verdict = await EncoderSelfTest(() => encoder).run();
      expect(verdict.passed, isTrue);
      expect(encoder.frames, 2);
      expect(EncoderSelfTest(() => encoder).feature, Feature.videoEncoder);
    });

    test('fails on empty output and on an unsupported platform', () async {
      expect((await EncoderSelfTest(() => _FakeEncoder(valid: false)).run()).passed, isFalse);
      final unsupported = await EncoderSelfTest(() => const UnsupportedTurnVideoEncoder()).run();
      expect(unsupported.passed, isFalse);
      expect(unsupported.code, 'encoder_unsupported');
    });
  });
}
