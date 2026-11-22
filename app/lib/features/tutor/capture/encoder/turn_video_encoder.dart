// The Student_Turn video encoder contract (Requirement 23). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';

/// Frame size and bitrates of one quality tier (design: quality ladder).
final class EncoderTierSpec {
  final EncoderTier tier;
  final int width;
  final int height;
  final int videoBitrate;
  final int audioBitrate;
  const EncoderTierSpec(this.tier, this.width, this.height, this.videoBitrate, this.audioBitrate);

  int get frameBytes => width * height * 4;

  static const t0 = EncoderTierSpec(EncoderTier.t0, 720, 540, 200000, 24000);
  static const t1 = EncoderTierSpec(EncoderTier.t1, 720, 540, 80000, 16000);
  static const t2 = EncoderTierSpec(EncoderTier.t2, 480, 360, 40000, 12000);

  /// Highest quality first.
  static const ladder = [t0, t1, t2];

  static EncoderTierSpec of(EncoderTier tier) => switch (tier) {
    EncoderTier.t0 || EncoderTier.unknown => t0,
    EncoderTier.t1 => t1,
    EncoderTier.t2 => t2,
  };
}

/// Audio format shared by every encoder: PCM16 little-endian, mono, 16 kHz.
abstract final class TurnAudioFormat {
  static const int sampleRate = 16000;
  static const int bytesPerSecond = sampleRate * 2;
}

/// Why an encoder cannot work here, as a code (never with content).
class EncoderException implements Exception {
  final String code;
  const EncoderException(this.code);

  @override
  String toString() => 'EncoderException($code)';
}

/// Encodes one Student_Turn as an MP4, one video frame and exactly one second of audio at a time, so the whole
/// turn is never held in memory. One turn at a time per encoder.
abstract interface class TurnVideoEncoder {
  /// Prepares an encode at [tier]. Throws [EncoderException] when the platform cannot encode.
  Future<void> setup(EncoderTierSpec tier);

  /// One RGBA frame of exactly `tier.frameBytes`.
  Future<void> appendVideoFrame(Uint8List rgba);

  /// Exactly [TurnAudioFormat.bytesPerSecond] bytes (one second). The caller zero-pads the last partial second.
  Future<void> appendAudioFrame(Uint8List pcm16Mono16k);

  /// Finishes the file and returns the MP4 bytes. Temporary files are removed.
  Future<Uint8List> finish();

  /// Drops the encode in progress and removes temporary files. Safe to call at any time.
  Future<void> abort();
}
