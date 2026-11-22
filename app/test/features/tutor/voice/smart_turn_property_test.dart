import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/smart_turn_input.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  const rates = [8000, 16000, 22050, 24000, 44100, 48000];
  // Lengths up to 11 s at 16 kHz and beyond 8 s at the higher rates.
  final audio = combine2(constantFrom(rates), integer(min: 0, max: 200000));

  // Feature: dwino-ai-platform, Property 9: Smart Turn input preparation
  property(
    'Feature: dwino-ai-platform, Property 9: exactly 128 000 samples, last resampled samples at the end, zeros before',
    () {
      forAll(audio, (v) {
        final (rate, length) = v;
        // A ramp makes every sample distinct, so a wrong offset shows.
        final input = Float32List.fromList([for (var i = 0; i < length; i++) (i % 4000) / 4000.0 - 0.5]);
        final prepared = SmartTurnInput.prepare(input, fromRate: rate);
        final resampled = SmartTurnInput.resample(input, rate);

        expect(prepared.length, 128000);
        final take = resampled.length < 128000 ? resampled.length : 128000;
        // The tail is the last `take` resampled samples, in order.
        expect(prepared.sublist(128000 - take), resampled.sublist(resampled.length - take));
        // Everything before the tail is zero.
        expect(prepared.sublist(0, 128000 - take).every((s) => s == 0), isTrue);
        // Resampling changes the length by the rate ratio, rounded down.
        expect(resampled.length, rate == 16000 ? length : (length * 16000 / rate).floor());
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 9: 16 kHz input is used as is', () {
    forAll(integer(min: 0, max: 150000), (length) {
      final input = Float32List.fromList([for (var i = 0; i < length; i++) i.toDouble()]);
      final prepared = SmartTurnInput.prepare(input);
      final take = length < 128000 ? length : 128000;
      expect(prepared.sublist(128000 - take), input.sublist(length - take));
    });
  });

  property('Feature: dwino-ai-platform, Property 9: resampling keeps a constant signal constant', () {
    forAll(combine2(constantFrom(rates), integer(min: 2, max: 5000)), (v) {
      final (rate, length) = v;
      final out = SmartTurnInput.resample(Float32List(length)..fillRange(0, length, 0.25), rate);
      expect(out.every((s) => (s - 0.25).abs() < 1e-6), isTrue);
    });
  });
}
