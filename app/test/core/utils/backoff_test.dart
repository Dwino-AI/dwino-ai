import 'dart:math';

import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

class _Fail implements Exception {}

void main() {
  // Feature: dwino-ai-platform, Property 42: Backoff bounds
  property('Feature: dwino-ai-platform, Property 42: Backoff bounds', () {
    forAll(
      combine4(
        integer(min: 0, max: 200),
        integer(min: 1, max: 5000), // base ms
        integer(min: 1, max: 600000), // cap ms
        integer(min: 0, max: 1 << 30), // seed
      ),
      (v) {
        final (attempt, baseMs, capMs, seed) = v;
        final backoff = Backoff(base: Duration(milliseconds: baseMs), cap: Duration(milliseconds: capMs));
        final upper = backoff.maxDelay(attempt);
        final exact = min(capMs.toDouble(), baseMs * pow(2, min(attempt, 30)).toDouble());
        expect(upper.inMicroseconds, exact.round() * 1000);
        expect(upper <= backoff.cap, isTrue);
        final d = backoff.delay(attempt, Random(seed));
        expect(d >= Duration.zero, isTrue);
        expect(d <= upper, isTrue);
      },
    );
  });

  property('Feature: dwino-ai-platform, Property 42: Backoff bounds (rate-limited preset: first delay <= 1 s, max <= 8 s)', () {
    forAll(integer(min: 0, max: 100), (attempt) {
      expect(Backoff.rateLimited.maxDelay(0) <= const Duration(seconds: 1), isTrue);
      expect(Backoff.rateLimited.maxDelay(attempt) <= const Duration(seconds: 8), isTrue);
    });
  });

  property('Feature: dwino-ai-platform, Property 42: Backoff bounds (at most maxAttempts tries)', () {
    forAll(combine2(integer(min: 1, max: 6), integer(min: 0, max: 1 << 20)), (v) async {
      final (maxAttempts, seed) = v;
      final backoff = Backoff(maxAttempts: maxAttempts);
      var calls = 0;
      final sleeps = <Duration>[];
      await expectLater(
        backoff.run<void>(
          () async {
            calls++;
            throw _Fail();
          },
          random: Random(seed),
          sleep: (d) async => sleeps.add(d),
        ),
        throwsA(isA<_Fail>()),
      );
      expect(calls, maxAttempts);
      expect(sleeps.length, maxAttempts - 1);
      for (var i = 0; i < sleeps.length; i++) {
        expect(sleeps[i] <= backoff.maxDelay(i), isTrue);
      }
    });
  });

  test('rate-limited requests make at most 3 attempts and a success stops the retries', () async {
    var calls = 0;
    final result = await Backoff.rateLimited.run<int>(
      () async {
        calls++;
        if (calls < 3) throw _Fail();
        return 7;
      },
      sleep: (_) async {},
    );
    expect(result, 7);
    expect(calls, 3);
    expect(Backoff.rateLimited.allows(3), isFalse);
  });

  test('retryIf false rethrows immediately', () async {
    var calls = 0;
    await expectLater(
      Backoff.userDriven.run<void>(
        () async {
          calls++;
          throw _Fail();
        },
        retryIf: (_) => false,
        sleep: (_) async {},
      ),
      throwsA(isA<_Fail>()),
    );
    expect(calls, 1);
  });
}
