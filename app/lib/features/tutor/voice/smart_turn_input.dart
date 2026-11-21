// Input preparation of Smart Turn v3.2 (Requirement 22.13, Property 9). Pure Dart.
//
// The ONNX model contains the Whisper feature extraction, so Dart only resamples to 16 kHz mono, keeps the last
// 8 seconds and pads with zeros on the left to exactly 128 000 samples.
import 'dart:typed_data';

abstract final class SmartTurnInput {
  static const int sampleRate = 16000;
  static const int windowSamples = 8 * sampleRate; // 128 000

  /// Linear-interpolation resampling of mono [samples] from [fromRate] to 16 kHz. A no-op at 16 kHz.
  static Float32List resample(Float32List samples, int fromRate) {
    if (fromRate == sampleRate || samples.isEmpty) return samples;
    final outLength = (samples.length * sampleRate / fromRate).floor();
    final out = Float32List(outLength);
    final step = fromRate / sampleRate;
    for (var i = 0; i < outLength; i++) {
      final position = i * step;
      final index = position.floor();
      final next = index + 1 < samples.length ? index + 1 : samples.length - 1;
      final fraction = position - index;
      out[i] = samples[index] + (samples[next] - samples[index]) * fraction;
    }
    return out;
  }

  /// The `[1, 128000]` tensor data: the last 8 s of [samples] at the end, zeros before them.
  static Float32List prepare(Float32List samples, {int fromRate = sampleRate}) {
    final mono16k = resample(samples, fromRate);
    final out = Float32List(windowSamples);
    final take = mono16k.length < windowSamples ? mono16k.length : windowSamples;
    out.setRange(windowSamples - take, windowSamples, mono16k, mono16k.length - take);
    return out;
  }
}
