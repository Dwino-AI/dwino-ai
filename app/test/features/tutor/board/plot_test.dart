import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/expression.dart';
import 'package:dwino_ai/features/tutor/board/plot/landmarks.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

PlotElement plot(String expr, {double x0 = -5, double x1 = 5, double? y0, double? y1, BRect? rect}) => PlotElement(
  id: 'p',
  origin: Origin.tutor,
  rect: rect ?? BRect.fromXYWH(100, 100, 800, 600),
  expression: expr,
  xMin: x0,
  xMax: x1,
  yMin: y0,
  yMax: y1,
  argb: 0,
);

void main() {
  group('PlotExpression', () {
    double? v(String s, double x) => PlotExpression.parse(s)?.call(x);

    test('evaluates arithmetic with precedence, powers and implicit multiplication', () {
      expect(v('1+2*3', 0), 7);
      expect(v('-x^2', 3), -9);
      expect(v('2^3^2', 0), 512);
      expect(v('2x+1', 4), 9);
      expect(v('(x+1)(x-1)', 3), 8);
      expect(v('3(x+1)', 1), 6);
      expect(v('2^-1', 0), 0.5);
      expect(v('x**2', 3), 9);
      expect(v('1.5e2', 0), 150);
      expect(v('2e', 0), closeTo(2 * math.e, 1e-12));
    });

    test('supports the function and constant allow-list', () {
      expect(v('sin(pi/2)', 0), closeTo(1, 1e-12));
      expect(v('ln(e)', 0), closeTo(1, 1e-12));
      expect(v('log(1000)', 0), closeTo(3, 1e-12));
      expect(v('sqrt(x)', 16), 4);
      expect(v('cbrt(x)', -8), closeTo(-2, 1e-12));
      expect(v('abs(x)', -3), 3);
      expect(v('tanh(x)', 100), 1);
      expect(v('1/x', 0)!.isInfinite, isTrue);
    });

    test('rejects everything outside the grammar', () {
      for (final bad in [
        '',
        '   ',
        'y',
        'x;1',
        'foo(x)',
        'sin x',
        'sin(',
        '(x',
        'x)',
        '1 +',
        'x = 2',
        'x\$',
        '"a"',
        'x.y',
        'Function.apply(x)',
        'x^',
        '1,2',
      ]) {
        expect(PlotExpression.parse(bad), isNull, reason: bad);
      }
    });

    test('limits length, nesting and size', () {
      expect(PlotExpression.parse('x' * 256), isNull); // one identifier "xxxx…" is not a name
      expect(PlotExpression.parse('1+' * 130 + '1'), isNull); // 261 characters
      expect(PlotExpression.parse('${'(' * 100}x${')' * 100}'), isNull); // too deep
      expect(PlotExpression.parse('${'x+' * 220}x'), isNull); // too many nodes
    });
  });

  group('PlotSampler', () {
    test('samples stay finite, inside the rectangle, and at most 2000', () {
      final p = plot('tan(x)', rect: BRect.fromXYWH(0, 0, 1600, 1200));
      final g = PlotSampler.sample(PlotSampler.resolve(p)!)!;
      var count = 0;
      for (final line in g.polylines) {
        for (final pt in line) {
          count++;
          expect(pt.isFinite, isTrue);
          expect(g.frame.rect.contains(pt), isTrue);
        }
      }
      expect(count, lessThanOrEqualTo(kMaxPlotSamples));
      expect(g.polylines.length, greaterThan(1)); // split at the asymptotes
    });

    test('an undefined expression yields no curve, an invalid one no frame', () {
      expect(PlotSampler.resolve(plot('foo(x)')), isNull);
      expect(PlotSampler.resolve(plot('sqrt(-1-x^2)')), isNull); // never finite
      expect(PlotSampler.resolve(plot('x', x0: 3, x1: 3)), isNull);
    });

    test('an explicit y range is respected and a slow plot is skipped', () {
      final frame = PlotSampler.resolve(plot('x^2', y0: 0, y1: 10))!;
      expect([frame.yMin, frame.yMax], [0, 10]);
      expect(PlotSampler.sample(frame, budget: Duration.zero, watch: Stopwatch()..start()), isNull);
    });

    test('the cache returns the same geometry for the same plot', () {
      final cache = PlotCache(capacity: 2);
      final a = cache.get(plot('x'));
      expect(identical(cache.get(plot('x')), a), isTrue);
      expect(cache.get(plot('foo(x)')), isNull);
    });
  });

  group('Landmarks', () {
    test('roots of a parabola, with the function near zero', () {
      final p = plot('x^2-4', y0: -6, y1: 6);
      final markers = Landmarks.compute(p, 'roots');
      expect(markers.length, 2);
      final frame = PlotSampler.resolve(p)!;
      final xs = [
        for (final m in markers) frame.xMin + (m.at.x - frame.rect.left) / frame.rect.width * (frame.xMax - frame.xMin),
      ];
      expect(xs[0], closeTo(-2, 1e-2));
      expect(xs[1], closeTo(2, 1e-2));
      for (final m in markers) {
        expect(frame.rect.contains(m.at), isTrue);
      }
    });

    test('a touching root, extrema, intercepts and inflection points', () {
      expect(Landmarks.compute(plot('x^2', y0: -1, y1: 10), 'roots'), hasLength(1));
      expect(Landmarks.compute(plot('-(x-1)^2+3', y0: -10, y1: 5), 'maxima'), hasLength(1));
      expect(Landmarks.compute(plot('x^3-3x', y0: -5, y1: 5), 'extrema'), hasLength(2));
      expect(Landmarks.compute(plot('(x-1)^2', y0: -1, y1: 10), 'minima').single.label, '(1, 0)');
      expect(Landmarks.compute(plot('x+2', y0: -10, y1: 10), 'y_intercept').single.label, '(0, 2)');
      expect(Landmarks.compute(plot('x^3', y0: -10, y1: 10), 'inflection_points'), hasLength(1));
    });

    test('names that do not apply are skipped', () {
      expect(Landmarks.compute(plot('x^2+1', y0: 0, y1: 10), 'roots'), isEmpty);
      expect(Landmarks.compute(plot('x', x0: 1, x1: 5), 'y_intercept'), isEmpty);
      expect(Landmarks.compute(plot('x'), 'nonsense'), isEmpty);
      expect(Landmarks.compute(plot('1/x', y0: -5, y1: 5), 'roots'), isEmpty); // the pole is not a root
      expect(Landmarks.compute(plot('tan(x)', x0: -1.5, x1: 1.5, y0: -5, y1: 5), 'roots'), hasLength(1));
    });
  });

  test('the board skips plots with an invalid expression and keeps valid ones', () {
    final s = const BoardState.empty();
    expect(s.tryApply(AddElement(plot('system(x)'))).skipped, SkipReason.invalid);
    expect(s.tryApply(AddElement(plot('sin(x)'))).skipped, isNull);
  });
}
