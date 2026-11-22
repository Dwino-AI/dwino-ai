import 'dart:math' as math;

import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

double _dot(List<double> a, List<double> b) {
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}

double _cos(List<double> a, List<double> b) => _dot(a, b) / math.sqrt(_dot(a, a) * _dot(b, b));

void main() {
  // Small integer components keep every comparison exact.
  final vector = list(integer(min: -3, max: 3), minLength: 4, maxLength: 4).map((l) => [for (final x in l) x.toDouble()]);

  // Feature: dwino-ai-platform, Property 58: Capability self-test rejects degenerate output
  property('Feature: dwino-ai-platform, Property 58: embeddings accepted only when useful', () {
    forAll(combine3(vector, vector, vector), (v) {
      final (a, b, c) = v;
      final vectors = [a, b, c];
      final degenerate = vectors.any((x) => x.every((e) => e == 0) || x.every((e) => e == x[0]));
      bool same(List<double> p, List<double> q) {
        for (var i = 0; i < p.length; i++) {
          if (p[i] != q[i]) return false;
        }
        return true;
      }

      final expected = !degenerate && !same(a, b) && !same(a, c) && !same(b, c) && _cos(a, b) > _cos(a, c);
      expect(SelfTestJudges.embeddings(vectors).passed, expected);
    });
  });

  // Audio: constant length 1 s at 1 kHz, amplitude and duration vary.
  final audioSpec = combine3(
    integer(min: 0, max: 20), // amplitude in thousandths
    integer(min: 1, max: 40), // duration in tenths of a second
    boolean(), // alternate sign (not constant) or flat
  );
  property('Feature: dwino-ai-platform, Property 58: audio accepted only when audible and the right length', () {
    forAll(audioSpec, (spec) {
      final (amp, tenths, alternating) = spec;
      final n = tenths * 100;
      final a = amp / 1000;
      final samples = [for (var i = 0; i < n; i++) alternating ? (i.isEven ? a : -a) : a];
      const floor = 0.005;
      final verdict = SelfTestJudges.audio(
        samples,
        sampleRate: 1000,
        expectedSeconds: 1.0,
        rmsFloor: floor,
        minRatio: 0.5,
        maxRatio: 2.0,
      );
      final seconds = tenths / 10;
      final expected = alternating && a >= floor && seconds >= 0.5 && seconds <= 2.0;
      expect(verdict.passed, expected);
    });
  });

  property('Feature: dwino-ai-platform, Property 58: VAD must separate speech from silence by the threshold', () {
    forAll(combine2(integer(min: 0, max: 100), integer(min: 0, max: 100)), (v) {
      final (s, q) = v;
      final verdict = SelfTestJudges.vad(s / 100, q / 100, separation: 0.3);
      expect(verdict.passed, s - q >= 30);
    });
  });

  property('Feature: dwino-ai-platform, Property 58: a rejected feature selects its documented fallback', () {
    final outcomes = constantFrom(SelfTestResult.values);
    forAll(combine2(constantFrom(Feature.values), outcomes), (v) {
      final (feature, result) = v;
      final matrix = MatrixResult(missingRequired: const [], states: {for (final f in Feature.values) f: FeatureState.unverified});
      final resolved = CapabilityResolver.resolve(
        matrix,
        {feature: SelfTestOutcome(result, DateTime.utc(2026))},
        const {},
      )[feature]!;
      if (result == SelfTestResult.passed) {
        expect(resolved.usable, isTrue);
        expect(resolved.fallback, isNull);
      } else {
        expect(resolved.usable, isFalse);
        expect(resolved.fallback, feature.fallback);
      }
    });
  });

  test('documented fallbacks', () {
    expect(Feature.localTts.fallback, Fallback.cloudTts);
    expect(Feature.retrieval.fallback, Fallback.lexicalIndex);
    expect(Feature.hybrid.fallback, Fallback.cloudRoute);
    expect(Feature.videoEncoder.fallback, Fallback.sessionsUnsupported);
    expect(Feature.turnDetector.fallback, Fallback.silenceTimeout);
  });
}
