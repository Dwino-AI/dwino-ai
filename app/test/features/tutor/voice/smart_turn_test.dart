import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn_input.dart';
import 'package:dwino_ai/features/tutor/voice/turn_detector_self_test.dart';
import 'package:flutter_test/flutter_test.dart';

class _Detector implements TurnDetector {
  final double value;
  _Detector(this.value);
  @override
  Future<double> probability(Float32List audio, {int sampleRate = 16000}) async => value;
  @override
  Future<void> dispose() async {}
}

void main() {
  test('short audio is left-padded with zeros and keeps its order at the end', () {
    final out = SmartTurnInput.prepare(Float32List.fromList([1, 2, 3]));
    expect(out.length, 128000);
    expect(out.sublist(0, 127997), everyElement(0));
    expect(out.sublist(127997), [1, 2, 3]);
  });

  test('long audio keeps only the last 8 seconds', () {
    final audio = Float32List.fromList([for (var i = 0; i < 200000; i++) i.toDouble()]);
    final out = SmartTurnInput.prepare(audio);
    expect(out.first, 72000);
    expect(out.last, 199999);
  });

  test('44.1 kHz audio is resampled to 16 kHz before windowing', () {
    final audio = Float32List(44100)..fillRange(0, 44100, 0.5);
    final out = SmartTurnInput.prepare(audio, fromRate: 44100);
    expect(out.sublist(128000 - 16000).every((s) => (s - 0.5).abs() < 1e-6), isTrue);
    expect(out.sublist(0, 128000 - 16000), everyElement(0));
  });

  test('complete means probability at least 0.5', () {
    expect(isTurnComplete(0.5), isTrue);
    expect(isTurnComplete(0.4999), isFalse);
    expect(isTurnComplete(0.7, threshold: 0.8), isFalse);
  });

  test('self-test accepts an in-range output and rejects NaN or out of range', () async {
    Future<bool> run(double v) => TurnDetectorSelfTest(
      openModel: () async => _Detector(v),
      closeModel: () async {},
      sample: () async => Float32List(16000),
    ).run().then((r) => r.passed);
    expect(await run(0.3), isTrue);
    expect(await run(double.nan), isFalse);
    expect(await run(-0.1), isFalse);
    expect(await run(1.5), isFalse);
  });
}
