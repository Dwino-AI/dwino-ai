import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/landmarks.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

String _expression(int kind, double a, double b, double c) => switch (kind % 8) {
  0 => '${a}x^2+${b}x+$c',
  1 => '$a*sin(${b.abs() + 0.5}x)+$c',
  2 => '$a*x^3-${b}x',
  3 => 'abs(x)-${a.abs()}',
  4 => '1/(x-$a)',
  5 => 'tan(x)+$c',
  6 => 'sqrt(x+${a.abs() + 3})*$b',
  _ => 'ln(x)+$c',
};

void main() {
  final param = float(min: -6, max: 6, nan: false, infinity: false);
  final spec = combine4(integer(min: 0, max: 7), param, param, param);
  final rectSpec = combine4(
    float(min: 0, max: 1200, nan: false, infinity: false),
    float(min: 0, max: 900, nan: false, infinity: false),
    float(min: 40, max: 1600, nan: false, infinity: false),
    float(min: 40, max: 1200, nan: false, infinity: false),
  );
  final landmarkName = constantFrom([...Landmarks.names, 'nonsense', 'asymptote']);

  PlotElement element(String expression, (double, double, double, double) r, {double? y0, double? y1}) => PlotElement(
    id: 'p',
    origin: Origin.tutor,
    rect: BRect.fromXYWH(r.$1, r.$2, r.$3, r.$4),
    expression: expression,
    xMin: -8,
    xMax: 8,
    yMin: y0,
    yMax: y1,
    argb: 0,
  );

  // Feature: dwino-ai-platform, Property 5: Plots and landmarks are computed on the device and stay in bounds
  property('Feature: dwino-ai-platform, Property 5: every plot sample is finite, inside the rectangle and equals the expression', () {
    forAll(combine2(spec, rectSpec), (v) {
      final e = element(_expression(v.$1.$1, v.$1.$2, v.$1.$3, v.$1.$4), v.$2);
      final frame = PlotSampler.resolve(e, budget: const Duration(seconds: 5));
      if (frame == null) return; // an expression with no finite value is skipped
      final g = PlotSampler.sample(frame, budget: const Duration(seconds: 5))!;
      var count = 0;
      for (final line in g.polylines) {
        expect(line.length, greaterThanOrEqualTo(2));
        for (final p in line) {
          count++;
          expect(p.isFinite, isTrue);
          expect(frame.rect.contains(p), isTrue, reason: '$p outside ${frame.rect}');
          // Derived only from the expression: map the point back and evaluate.
          final x = frame.xMin + (p.x - frame.rect.left) / frame.rect.width * (frame.xMax - frame.xMin);
          final y = frame.expression(x);
          expect(frame.showsY(y), isTrue);
          expect(p.y, closeTo(frame.toBoardY(y), 1e-6));
        }
      }
      expect(count, lessThanOrEqualTo(kMaxPlotSamples));
    });
  });

  property('Feature: dwino-ai-platform, Property 5: landmark markers lie in the rectangle and roots are zeros', () {
    forAll(combine3(spec, rectSpec, landmarkName), (v) {
      final e = element(_expression(v.$1.$1, v.$1.$2, v.$1.$3, v.$1.$4), v.$2, y0: -30, y1: 30);
      final frame = PlotSampler.resolve(e);
      final markers = Landmarks.compute(e, v.$3, budget: const Duration(seconds: 5));
      if (frame == null || !Landmarks.names.contains(v.$3)) {
        expect(markers, isEmpty); // names that do not apply are skipped
        return;
      }
      expect(markers.length, lessThanOrEqualTo(20));
      for (final m in markers) {
        expect(frame.rect.contains(m.at), isTrue);
        final x = frame.xMin + (m.at.x - frame.rect.left) / frame.rect.width * (frame.xMax - frame.xMin);
        final y = frame.expression(x);
        if (v.$3 == 'roots' || v.$3 == 'x_intercepts') {
          // The board position loses some precision, so allow for the slope: f(x) ~ slope * dx.
          expect(y.abs(), lessThan(0.05), reason: '${e.expression} root at $x gives $y');
        }
      }
    });
  });

  property('Feature: dwino-ai-platform, Property 5: invalid or hostile expressions give no plot', () {
    forAll(constantFrom(['', 'x;', 'system(x)', 'x=1', '1/', 'x' * 300, 'a+b']), (bad) {
      final e = element(bad, (0, 0, 100, 100));
      expect(PlotSampler.resolve(e), isNull);
      expect(Landmarks.compute(e, 'roots'), isEmpty);
    });
  });
}
