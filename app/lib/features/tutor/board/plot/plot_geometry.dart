// Sampling of plots on the device (Requirement 24.4, 27.12, Property 5). Pure Dart.
import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/expression.dart';

/// Most samples of one plot.
const int kMaxPlotSamples = 2000;

/// A plot is skipped when sampling takes longer than this.
const Duration kPlotBudget = Duration(milliseconds: 50);

/// A plot mapped into board space: where `x` and `y` fall inside [rect].
final class PlotFrame {
  final PlotExpression expression;

  /// The other functions of the plot, drawn on the same axes.
  final List<PlotExpression> extras;
  final BRect rect;
  final double xMin;
  final double xMax;
  final double yMin;
  final double yMax;
  const PlotFrame({
    required this.expression,
    this.extras = const [],
    required this.rect,
    required this.xMin,
    required this.xMax,
    required this.yMin,
    required this.yMax,
  });

  double toBoardX(double x) => rect.left + (x - xMin) / (xMax - xMin) * rect.width;
  double toBoardY(double y) => rect.bottom - (y - yMin) / (yMax - yMin) * rect.height;

  /// Every function of the plot, the first one first.
  List<PlotExpression> get expressions => [expression, ...extras];

  /// Whether a function value lies in the visible range.
  bool showsY(double y) => y.isFinite && y >= yMin && y <= yMax;
}

/// The curve of a plot as polylines in board coordinates. A new polyline starts wherever the function is
/// undefined, leaves the visible range or jumps across it.
final class PlotGeometry {
  final PlotFrame frame;

  /// The curve of the first function.
  final List<List<Pt>> polylines;

  /// The curves of the other functions, in the order of [PlotFrame.extras].
  final List<List<List<Pt>>> extraLines;
  const PlotGeometry(this.frame, this.polylines, [this.extraLines = const []]);

  /// The curves of every function, the first one first.
  List<List<List<Pt>>> get lines => [polylines, ...extraLines];
}

abstract final class PlotSampler {
  /// Resolves the element's expression and visible range. Null when the expression is invalid, the range is
  /// empty, or the element has no finite value to scale to.
  ///
  /// With no explicit `yMin` and `yMax`, the range follows the middle 98% of the finite samples with a margin.
  static PlotFrame? resolve(PlotElement element, {Duration budget = kPlotBudget, Stopwatch? watch}) {
    final parsed = [for (final s in element.series) PlotExpression.parse(s.expression)];
    if (parsed.any((e) => e == null)) return null;
    final expression = parsed.first!;
    final extras = [for (final e in parsed.skip(1)) e!];
    final rect = BoardGeometry.clampRect(element.rect);
    if (rect == null || rect.width <= 0 || rect.height <= 0) return null;
    final xMin = element.xMin, xMax = element.xMax;
    if (!xMin.isFinite || !xMax.isFinite || !(xMin < xMax)) return null;
    var yMin = element.yMin, yMax = element.yMax;
    if (yMin != null && !yMin.isFinite || yMax != null && !yMax.isFinite) return null;
    if (yMin == null || yMax == null) {
      final auto = _autoRange([expression, ...extras], xMin, xMax, budget, watch ?? (Stopwatch()..start()));
      if (auto == null) return null;
      yMin ??= auto.$1;
      yMax ??= auto.$2;
    }
    if (!(yMin < yMax)) return null;
    return PlotFrame(
      expression: expression,
      extras: extras,
      rect: rect,
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
    );
  }

  /// The range that shows every function, since they share the axes.
  static (double, double)? _autoRange(
    List<PlotExpression> fs,
    double xMin,
    double xMax,
    Duration budget,
    Stopwatch watch,
  ) {
    const n = 400;
    final values = <double>[];
    for (final f in fs) {
      for (var i = 0; i <= n; i++) {
        if (i % 64 == 0 && watch.elapsed > budget) return null;
        final y = f(xMin + (xMax - xMin) * i / n);
        if (y.isFinite) values.add(y);
      }
    }
    if (values.isEmpty) return null;
    values.sort();
    final lo = values[(values.length * 0.01).floor()];
    final hi = values[math.min(values.length - 1, (values.length * 0.99).ceil())];
    if (hi - lo < 1e-9) return (lo - 1, hi + 1);
    final margin = (hi - lo) * 0.1;
    return (lo - margin, hi + margin);
  }

  /// Samples the curve: at most [kMaxPlotSamples] points, all finite and inside the frame rectangle. Null when
  /// sampling exceeds [budget] (the plot is then skipped).
  static PlotGeometry? sample(PlotFrame frame, {Duration budget = kPlotBudget, Stopwatch? watch}) {
    final clock = watch ?? (Stopwatch()..start());
    final all = <List<List<Pt>>>[];
    for (final f in frame.expressions) {
      final lines = _curve(frame, f, budget, clock);
      if (lines == null) return null;
      all.add(lines);
    }
    return PlotGeometry(frame, all.first, all.skip(1).toList());
  }

  static List<List<Pt>>? _curve(PlotFrame frame, PlotExpression f, Duration budget, Stopwatch clock) {
    final n = frame.rect.width.ceil().clamp(2, kMaxPlotSamples);
    final lines = <List<Pt>>[];
    var current = <Pt>[];
    double? lastPy;
    void flush() {
      if (current.length >= 2) lines.add(current);
      current = <Pt>[];
      lastPy = null;
    }

    for (var i = 0; i < n; i++) {
      if (i % 64 == 0 && clock.elapsed > budget) return null;
      final x = frame.xMin + (frame.xMax - frame.xMin) * i / (n - 1);
      final y = f(x);
      if (!frame.showsY(y)) {
        flush();
        continue;
      }
      final px = frame.toBoardX(x).clamp(frame.rect.left, frame.rect.right).toDouble();
      final py = frame.toBoardY(y).clamp(frame.rect.top, frame.rect.bottom).toDouble();
      // A jump across most of the height is an asymptote or a step, not a line to draw.
      if (lastPy != null && (py - lastPy!).abs() > frame.rect.height * 0.8) flush();
      current.add(Pt(px, py));
      lastPy = py;
    }
    flush();
    return lines;
  }
}

/// Small LRU cache of sampled plots keyed by expression, range and rectangle.
class PlotCache {
  final int capacity;
  final Map<String, PlotGeometry?> _entries = {};
  PlotCache({this.capacity = 64});

  static String keyOf(PlotElement e) =>
      '${e.series.map((s) => s.expression).join(';')}|${e.xMin}|${e.xMax}|${e.yMin}|${e.yMax}|${e.rect.left},${e.rect.top},${e.rect.right},${e.rect.bottom}';

  PlotGeometry? get(PlotElement element) {
    final key = keyOf(element);
    if (_entries.containsKey(key)) {
      final hit = _entries.remove(key);
      _entries[key] = hit;
      return hit;
    }
    final frame = PlotSampler.resolve(element);
    final geometry = frame == null ? null : PlotSampler.sample(frame);
    _entries[key] = geometry;
    if (_entries.length > capacity) _entries.remove(_entries.keys.first);
    return geometry;
  }
}
