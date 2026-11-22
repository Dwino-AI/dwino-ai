// Fallback where no encoder exists: the turn is sent as audio with the board described in text.
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';

TurnVideoEncoder createPlatformEncoder() => const UnsupportedTurnVideoEncoder();

Future<void> cleanTurnEncodingFiles() async {}

class UnsupportedTurnVideoEncoder implements TurnVideoEncoder {
  const UnsupportedTurnVideoEncoder();

  @override
  Future<void> setup(EncoderTierSpec tier) => throw const EncoderException('encoder_unsupported');

  @override
  Future<void> appendVideoFrame(Uint8List rgba) => throw const EncoderException('encoder_unsupported');

  @override
  Future<void> appendAudioFrame(Uint8List pcm16Mono16k) => throw const EncoderException('encoder_unsupported');

  @override
  Future<Uint8List> finish() => throw const EncoderException('encoder_unsupported');

  @override
  Future<void> abort() async {}
}
