// Landmarks computed on the device from names (Requirement 24.5, Property 5). Pure Dart.
import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/expression.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';

abstract final class Landmarks {
  /// Names the Tutor may request.
  static const List<String> names = [
    'roots',
    'x_intercepts',
    'y_intercept',
    'intercepts',
    'maxima',
    'minima',
    'extrema',
    'vertex',
    'inflection_points',
    'intersections',
  ];

  /// A root counts only when the function is this close to zero there. Rejects the poles of tan(x) or 1/x,
  /// where a sign change has no zero.
  static const double rootTolerance = 1e-6;

  static const int _grid = 1600;
  static const int _maxMarkers = 20;

  /// The markers for [name] on a plot, or an empty list when the name does not apply (unknown name, or nothing
  /// of that kind inside the visible range). Every marker lies on the curve inside the frame rectangle.
  static List<Marker> compute(PlotElement plot, String name, {Duration budget = kPlotBudget}) {
    final frame = PlotSampler.resolve(plot, budget: budget);
    if (frame == null) return const [];
    return computeFor(frame, name, budget: budget);
  }

  static List<Marker> computeFor(PlotFrame frame, String name, {Duration budget = kPlotBudget}) {
    final watch = Stopwatch()..start();
    final points = switch (name.toLowerCase()) {
      'roots' || 'x_intercepts' => _roots(frame, watch, budget),
      'y_intercept' => _yIntercept(frame),
      'intercepts' => [..._roots(frame, watch, budget), ..._yIntercept(frame)],
      'maxima' => _extrema(frame, watch, budget, maxima: true, minima: false),
      'minima' => _extrema(frame, watch, budget, maxima: false, minima: true),
      'extrema' || 'vertex' => _extrema(frame, watch, budget, maxima: true, minima: true),
      'inflection_points' => _inflections(frame, watch, budget),
      'intersections' => _intersections(frame, watch, budget),
      _ => const <(double, double)>[],
    };
    final markers = <Marker>[];
    for (final (x, y) in points) {
      if (!frame.showsY(y) || x < frame.xMin || x > frame.xMax) continue;
      final at = Pt(
        frame.toBoardX(x).clamp(frame.rect.left, frame.rect.right).toDouble(),
        frame.toBoardY(y).clamp(frame.rect.top, frame.rect.bottom).toDouble(),
      );
      markers.add(Marker(at, '(${_fmt(x, (frame.xMax - frame.xMin) * 1e-9)}, ${_fmt(y, (frame.yMax - frame.yMin) * 1e-9)})'));
      if (markers.length >= _maxMarkers) break;
    }
    return markers;
  }

  /// Three significant digits; values within [zeroBelow] of zero print as 0.
  static String _fmt(double v, double zeroBelow) {
    if (v.abs() < zeroBelow) return '0';
    final rounded = double.parse(v.toStringAsPrecision(3));
    if (rounded == 0) return '0';
    return rounded == rounded.roundToDouble() && rounded.abs() < 1e6
        ? rounded.toInt().toString()
        : rounded.toString();
  }

  /// Where the functions of a plot cross each other: the roots of every pairwise difference, placed on the first
  /// function of the pair. A plot of one function has none.
  static List<(double, double)> _intersections(PlotFrame f, Stopwatch watch, Duration budget) {
    final fs = f.expressions;
    final out = <(double, double)>[];
    final tolerance = (f.xMax - f.xMin) * 1e-6;
    for (var i = 0; i < fs.length; i++) {
      for (var j = i + 1; j < fs.length; j++) {
        final a = fs[i], b = fs[j];
        final diff = PlotFrame(
          expression: PlotExpression.fromFunction('${a.source}-(${b.source})', (x) => a(x) - b(x)),
          rect: f.rect,
          xMin: f.xMin,
          xMax: f.xMax,
          yMin: f.yMin,
          yMax: f.yMax,
        );
        for (final (x, _) in _roots(diff, watch, budget)) {
          if (out.any((p) => (p.$1 - x).abs() <= tolerance)) continue;
          final y = a(x);
          if (y.isFinite) out.add((x, y));
        }
      }
    }
    out.sort((p, q) => p.$1.compareTo(q.$1));
    return out;
  }

  static List<(double, double)> _yIntercept(PlotFrame frame) {
    if (frame.xMin > 0 || frame.xMax < 0) return const [];
    final y = frame.expression(0);
    return y.isFinite ? [(0, y)] : const [];
  }

  static List<double> _grids(PlotFrame f) => [for (var i = 0; i <= _grid; i++) f.xMin + (f.xMax - f.xMin) * i / _grid];

  static List<(double, double)> _roots(PlotFrame f, Stopwatch watch, Duration budget) {
    final xs = _grids(f);
    final ys = [for (final x in xs) f.expression(x)];
    final found = <double>[];
    void add(double x) {
      final tolerance = (f.xMax - f.xMin) * 1e-6;
      if (found.every((r) => (r - x).abs() > tolerance)) found.add(x);
    }

    for (var i = 0; i < xs.length; i++) {
      if (i % 128 == 0 && watch.elapsed > budget) break;
      if (!ys[i].isFinite) continue;
      if (ys[i] == 0) {
        add(xs[i]);
        continue;
      }
      if (i + 1 >= xs.length || !ys[i + 1].isFinite) continue;
      if ((ys[i] < 0) != (ys[i + 1] < 0) && ys[i + 1] != 0) {
        var lo = xs[i], hi = xs[i + 1];
        var flo = ys[i];
        for (var k = 0; k < 80; k++) {
          final mid = (lo + hi) / 2;
          final fm = f.expression(mid);
          if (!fm.isFinite) break;
          if ((fm < 0) == (flo < 0)) {
            lo = mid;
            flo = fm;
          } else {
            hi = mid;
          }
        }
        final x = (lo + hi) / 2;
        final y = f.expression(x);
        if (y.isFinite && y.abs() < rootTolerance) add(x);
      }
    }
    // Roots where the curve touches zero without crossing (x^2): a minimum of |f| that is zero.
    for (final (x, y) in _extrema(f, watch, budget, maxima: true, minima: true)) {
      if (y.abs() < rootTolerance) add(x);
    }
    found.sort();
    return [for (final x in found) (x, 0.0)];
  }

  static List<(double, double)> _extrema(PlotFrame f, Stopwatch watch, Duration budget, {required bool maxima, required bool minima}) {
    final xs = _grids(f);
    final ys = [for (final x in xs) f.expression(x)];
    final out = <(double, double)>[];
    final scale = math.max(f.yMax - f.yMin, 1e-12);
    for (var i = 1; i + 1 < xs.length; i++) {
      if (i % 128 == 0 && watch.elapsed > budget) break;
      final a = ys[i - 1], b = ys[i], c = ys[i + 1];
      if (!a.isFinite || !b.isFinite || !c.isFinite) continue;
      final isMax = b > a && b >= c;
      final isMin = b < a && b <= c;
      if (!(isMax && maxima) && !(isMin && minima)) continue;
      // Refine inside [x(i-1), x(i+1)] by golden-section search.
      var lo = xs[i - 1], hi = xs[i + 1];
      final sign = isMax ? -1.0 : 1.0; // minimise sign * f
      const gr = 0.6180339887498949;
      var x1 = hi - gr * (hi - lo), x2 = lo + gr * (hi - lo);
      var f1 = sign * f.expression(x1), f2 = sign * f.expression(x2);
      for (var k = 0; k < 60; k++) {
        if (!f1.isFinite || !f2.isFinite) break;
        if (f1 < f2) {
          hi = x2;
          x2 = x1;
          f2 = f1;
          x1 = hi - gr * (hi - lo);
          f1 = sign * f.expression(x1);
        } else {
          lo = x1;
          x1 = x2;
          f1 = f2;
          x2 = lo + gr * (hi - lo);
          f2 = sign * f.expression(x2);
        }
      }
      final x = (lo + hi) / 2;
      final y = f.expression(x);
      if (!y.isFinite) continue;
      // A real turning point, not a plateau or noise: clearly beyond both neighbours.
      final neighbour = isMax ? math.max(a, c) : math.min(a, c);
      if ((y - neighbour).abs() <= scale * 1e-12 && (b - neighbour).abs() <= scale * 1e-12) continue;
      if (out.isEmpty || (out.last.$1 - x).abs() > (f.xMax - f.xMin) * 1e-4) out.add((x, y));
    }
    return out;
  }

  static List<(double, double)> _inflections(PlotFrame f, Stopwatch watch, Duration budget) {
    final h = (f.xMax - f.xMin) * 2e-3;
    double d2(double x) => (f.expression(x + h) - 2 * f.expression(x) + f.expression(x - h)) / (h * h);
    final xs = [for (var i = 1; i < 400; i++) f.xMin + (f.xMax - f.xMin) * i / 400];
    final out = <(double, double)>[];
    // Track the last non-zero sign so a sample that is exactly zero (x^3 at 0) still brackets a sign change.
    double? lastX;
    double lastValue = 0;
    for (final x in xs) {
      if (watch.elapsed > budget) break;
      final v = d2(x);
      if (!v.isFinite) {
        lastX = null;
        continue;
      }
      if (v == 0) continue;
      if (lastX != null && (lastValue < 0) != (v < 0)) {
        var lo = lastX, hi = x;
        final lowNegative = lastValue < 0;
        for (var k = 0; k < 50; k++) {
          final mid = (lo + hi) / 2;
          final m = d2(mid);
          if (!m.isFinite) break;
          if (m == 0) {
            lo = hi = mid;
            break;
          }
          if ((m < 0) == lowNegative) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        final at = (lo + hi) / 2;
        final y = f.expression(at);
        // Reject poles: the second derivative flips sign across an asymptote with |f| exploding.
        if (y.isFinite && y.abs() < 1e9 && f.showsY(y)) out.add((at, y));
      }
      lastX = x;
      lastValue = v;
    }
    return out;
  }
}
