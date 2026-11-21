import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/core/utils/wav.dart';
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:dwino_ai/features/tutor/voice/vad_self_test.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gives a high probability to loud windows and a low one to quiet windows.
class _EnergyModel implements VadModel {
  int resets = 0;
  @override
  Future<double> probability(Float32List window) async {
    var sum = 0.0;
    for (final s in window) {
      sum += s * s;
    }
    return (sum / window.length) > 1e-4 ? 0.95 : 0.02;
  }

  @override
  Future<void> reset() async => resets++;
  @override
  Future<void> dispose() async {}
}

class _DeadModel extends _EnergyModel {
  @override
  Future<double> probability(Float32List window) async => 0.4;
}

void main() {
  test('the bundled clip is 16 kHz mono speech of a few seconds', () {
    final wav = WavAudio.decode(File('assets/selftest/speech_16k.wav').readAsBytesSync());
    expect(wav.sampleRate, 16000);
    expect(wav.samples.length / 16000, inInclusiveRange(2, 10));
    final peak = wav.samples.fold<double>(0, (m, s) => s.abs() > m ? s.abs() : m);
    expect(peak, greaterThan(0.05));
  });

  test('wav round trip', () {
    final samples = Float32List.fromList([0, 0.5, -0.5, 0.999]);
    final back = WavAudio.decode(WavAudio.encode(samples, 16000));
    expect(back.sampleRate, 16000);
    for (var i = 0; i < samples.length; i++) {
      expect(back.samples[i], closeTo(samples[i], 1e-3));
    }
    expect(() => WavAudio.decode(Uint8List(10)), throwsFormatException);
  });

  VadSelfTest test0(VadModel model) => VadSelfTest(
    openModel: () async => model,
    closeModel: () async {},
    speechClip: () async => WavAudio.decode(File('assets/selftest/speech_16k.wav').readAsBytesSync()).samples,
    separation: 0.3,
  );

  test('a model that separates speech from silence passes', () async {
    final verdict = await test0(_EnergyModel()).run();
    expect(verdict.passed, isTrue);
  });

  test('a model with a flat answer is rejected', () async {
    final verdict = await test0(_DeadModel()).run();
    expect(verdict.passed, isFalse);
    expect(verdict.code, 'separation');
  });

  test('quiet noise is not digital silence and stays below speech level', () {
    final n = quietNoise(1000);
    expect(n.any((s) => s != 0), isTrue);
    expect(n.every((s) => s.abs() <= 0.001), isTrue);
  });
}
