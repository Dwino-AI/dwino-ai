// Painters for committed ink and the stroke being drawn (design: board engine, rendering performance).
import 'dart:math' as math;

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:flutter/widgets.dart';

/// The board palette resolved for the current theme.
@immutable
class BoardInkPalette {
  final Color ink;
  final Color blue;
  final Color red;
  final Color green;
  final Color orange;
  const BoardInkPalette({
    required this.ink,
    required this.blue,
    required this.red,
    required this.green,
    required this.orange,
  });

  factory BoardInkPalette.of(DwinoColors c) => BoardInkPalette(
    ink: c.boardInk,
    blue: c.info,
    red: c.danger,
    green: c.success,
    orange: c.warning,
  );

  Color of(BoardColor color) => switch (color) {
    BoardColor.ink => ink,
    BoardColor.blue => blue,
    BoardColor.red => red,
    BoardColor.green => green,
    BoardColor.orange => orange,
  };

  @override
  bool operator ==(Object other) =>
      other is BoardInkPalette &&
      other.ink == ink &&
      other.blue == blue &&
      other.red == red &&
      other.green == green &&
      other.orange == orange;

  @override
  int get hashCode => Object.hash(ink, blue, red, green, orange);
}

/// Resolves a stored colour: a palette code follows the theme, any other value is a literal ARGB colour.
Color resolveBoardColor(int argb, BoardInkPalette palette) {
  final named = BoardColor.fromCode(argb);
  return named == null ? Color(argb) : palette.of(named);
}

/// One batch of consecutive strokes in z-order. Each stroke is one [Path], with no `saveLayer`.
class StrokesPainter extends CustomPainter {
  final List<InkStroke> strokes;
  final BoardInkPalette palette;
  const StrokesPainter(this.strokes, this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in strokes) {
      paint
        ..color = resolveBoardColor(s.argb, palette)
        ..strokeWidth = s.width;
      paintStroke(canvas, s.points, paint);
    }
  }

  @override
  bool shouldRepaint(StrokesPainter old) {
    if (old.palette != palette || old.strokes.length != strokes.length)
      return true;
    for (var i = 0; i < strokes.length; i++) {
      if (!identical(old.strokes[i], strokes[i])) return true;
    }
    return false;
  }
}

/// Draws a polyline smoothed through segment midpoints; a single point is a dot.
void paintStroke(Canvas canvas, List<Pt> pts, Paint paint) {
  if (pts.isEmpty) return;
  if (pts.length == 1) {
    canvas.drawCircle(
      Offset(pts[0].x, pts[0].y),
      paint.strokeWidth / 2,
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.fill,
    );
    return;
  }
  final path = Path()..moveTo(pts[0].x, pts[0].y);
  if (pts.length == 2) {
    path.lineTo(pts[1].x, pts[1].y);
  } else {
    for (var i = 1; i < pts.length - 1; i++) {
      final mx = (pts[i].x + pts[i + 1].x) / 2,
          my = (pts[i].y + pts[i + 1].y) / 2;
      path.quadraticBezierTo(pts[i].x, pts[i].y, mx, my);
    }
    path.lineTo(pts.last.x, pts.last.y);
  }
  canvas.drawPath(path, paint);
}

/// The stroke, line or eraser ring being drawn. Repaints per accepted point.
class LiveStrokePainter extends CustomPainter {
  final ValueNotifier<LiveStroke?> live;
  final BoardInkPalette palette;
  final Color eraserColor;
  LiveStrokePainter({
    required this.live,
    required this.palette,
    required this.eraserColor,
  }) : super(repaint: live);

  @override
  void paint(Canvas canvas, Size size) {
    final s = live.value;
    if (s == null || s.points.isEmpty) return;
    if (s.tool == BoardTool.eraser) {
      final p = s.points.last;
      canvas.drawCircle(
        Offset(p.x, p.y),
        s.width,
        Paint()
          ..color = eraserColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      return;
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = resolveBoardColor(s.argb, palette)
      ..strokeWidth = s.width;
    paintStroke(canvas, s.points, paint);
  }

  @override
  bool shouldRepaint(LiveStrokePainter old) =>
      old.palette != palette || old.eraserColor != eraserColor;
}

/// The dot grid of the paper: a faint guide for the eye that does not compete with ink. Screen only; the picture
/// sent to the Tutor has no grid.
class BoardGridPainter extends CustomPainter {
  final Color color;
  const BoardGridPainter(this.color);

  static const double spacing = 40;
  static const double dotRadius = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color;
    for (var x = spacing; x < size.width; x += spacing) {
      for (var y = spacing; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, dot);
      }
    }
  }

  @override
  bool shouldRepaint(BoardGridPainter old) => old.color != color;
}

/// Markers computed for a landmark element: a dot and a short label per marker.
class LandmarkPainter extends CustomPainter {
  final LandmarkElement element;
  final Color color;
  final Color labelColor;
  const LandmarkPainter(this.element, this.color, this.labelColor);

  static const double dotRadius = 7;
  static const double labelSize = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color;
    for (final m in element.markers) {
      canvas.drawCircle(Offset(m.at.x, m.at.y), dotRadius, dot);
      if (m.label.isEmpty) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: m.label,
          style: TextStyle(fontSize: labelSize, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, Offset(m.at.x + dotRadius + 4, m.at.y - tp.height - 2));
    }
  }

  @override
  bool shouldRepaint(LandmarkPainter old) =>
      !identical(old.element, element) ||
      old.color != color ||
      old.labelColor != labelColor;
}

// ---------------------------------------------------------------------------
// Tick helpers — spacing and label formatting for plot axes.
// ---------------------------------------------------------------------------

/// Spacing between axis tick marks for a data range: 1 unit whenever that
/// stays readable, otherwise the next 1 / 2 / 5 / 10 step that keeps ~8 ticks.
double plotTickStep(double range) {
  if (!range.isFinite || range <= 0) return 1;
  final raw = range / 8;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  final normalised = raw / magnitude;
  final factor = normalised < 1.5
      ? 1.0
      : normalised < 3.5
      ? 2.0
      : normalised < 7.5
      ? 5.0
      : 10.0;
  return factor * magnitude;
}

/// Tick values inside [min, max] at [plotTickStep] spacing, aligned to
/// multiples of the step so integer data gets integer ticks.
List<double> plotTicks(double min, double max) {
  final step = plotTickStep(max - min);
  final out = <double>[];
  var v = (min / step).ceil() * step;
  while (v <= max + step * 1e-9) {
    out.add(v == 0 ? 0 : v);
    v += step;
  }
  return out;
}

/// Label for a tick value: integers without a decimal point, smaller steps
/// with just the decimals they need.
String plotTickLabel(double value, double step) {
  if (step >= 1) return value.toStringAsFixed(0);
  final decimals = step >= 0.1 ? 1 : 2;
  return value.toStringAsFixed(decimals);
}

// ---------------------------------------------------------------------------

/// A sampled plot: frame border, axes, ticks, curves and a legend when
/// multiple functions are drawn. Coordinates are board units.
/// [color] is the colour of the first function and [extraColors] those of the
/// others; [labels] name the functions in a small legend.
class PlotPainter extends CustomPainter {
  final PlotGeometry geometry;
  final Color color;
  final Color axisColor;
  final List<Color> extraColors;
  final List<String?> labels;
  const PlotPainter(
    this.geometry,
    this.color,
    this.axisColor, {
    this.extraColors = const [],
    this.labels = const [],
  });

  static const double curveWidth = 3;
  static const double axisWidth = 1.5;
  static const double legendSize = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final f = geometry.frame;

    // The element sits at rect.topLeft – work in board space.
    canvas.translate(-f.rect.left, -f.rect.top);

    final rect = Rect.fromLTRB(
      f.rect.left,
      f.rect.top,
      f.rect.right,
      f.rect.bottom,
    );

    final axis = Paint()
      ..color = axisColor
      ..strokeWidth = axisWidth;

    // Axes (draw before frame so the border sits on top of them).
    if (f.yMin <= 0 && f.yMax >= 0) {
      final y = f.toBoardY(0);
      canvas.drawLine(Offset(f.rect.left, y), Offset(f.rect.right, y), axis);
    }
    if (f.xMin <= 0 && f.xMax >= 0) {
      final x = f.toBoardX(0);
      canvas.drawLine(Offset(x, f.rect.top), Offset(x, f.rect.bottom), axis);
    }

    // Tick marks + their labels.
    _paintTicks(canvas, f);

    // Frame border (first pass, under curves).
    final borderPaint = Paint()
      ..color = axisColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(rect, borderPaint);

    // Clip so curves exit through the border at their true angle rather than
    // being clamped flat along the top/bottom edge.
    canvas.save();
    canvas.clipRect(rect);

    final colors = [color, ...extraColors];
    final lines = geometry.lines;
    for (var s = 0; s < lines.length; s++) {
      final curve = Paint()
        ..color = s < colors.length ? colors[s] : color
        ..style = PaintingStyle.stroke
        ..strokeWidth = curveWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final line in lines[s]) {
        final path = Path()..moveTo(line.first.x, line.first.y);
        for (var i = 1; i < line.length; i++) {
          path.lineTo(line[i].x, line[i].y);
        }
        canvas.drawPath(path, curve);
      }
    }

    canvas.restore();

    // Frame border again on top so a curve that exits through the border does
    // not paint over it.
    canvas.drawRect(rect, borderPaint);

    if (lines.length > 1) _legend(canvas, f.rect, colors);
  }

  /// Small tick bars (usually every 1 unit) plus their values, on the zero
  /// axes when inside the plot and on the frame edge otherwise.
  void _paintTicks(Canvas canvas, PlotFrame f) {
    final tickPaint = Paint()
      ..color = axisColor
      ..strokeWidth = 1.5;
    final labelStyle = TextStyle(color: axisColor.withValues(alpha: 0.7), fontSize: 11);

    final xZeroInside = f.yMin < 0 && f.yMax > 0;
    final yZeroInside = f.xMin < 0 && f.xMax > 0;
    final xAxisY = xZeroInside ? f.toBoardY(0) : f.rect.bottom;
    final yAxisX = yZeroInside ? f.toBoardX(0) : f.rect.left;
    final xStep = plotTickStep(f.xMax - f.xMin);
    final yStep = plotTickStep(f.yMax - f.yMin);

    for (final v in plotTicks(f.xMin, f.xMax)) {
      final x = f.toBoardX(v);
      final from = xZeroInside ? xAxisY - 4 : f.rect.bottom - 8;
      final to = xZeroInside ? xAxisY + 4 : f.rect.bottom;
      canvas.drawLine(Offset(x, from), Offset(x, to), tickPaint);
      if (v == 0) continue; // origin label would collide with y-axis labels
      final text = plotTickLabel(v, xStep);
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = (x - tp.width / 2).clamp(f.rect.left, f.rect.right - tp.width);
      final ly = xZeroInside
          ? math.min(xAxisY + 5, f.rect.bottom - tp.height - 2)
          : f.rect.bottom - tp.height - 10;
      tp.paint(canvas, Offset(lx.toDouble(), ly));
    }

    for (final v in plotTicks(f.yMin, f.yMax)) {
      final y = f.toBoardY(v);
      final from = yZeroInside ? yAxisX - 4 : f.rect.left;
      final to = yZeroInside ? yAxisX + 4 : f.rect.left + 8;
      canvas.drawLine(Offset(from, y), Offset(to, y), tickPaint);
      if (v == 0) continue;
      final text = plotTickLabel(v, yStep);
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = yZeroInside
          ? math.max(f.rect.left + 2, yAxisX - tp.width - 6)
          : f.rect.left + 10;
      final ly = (y - tp.height / 2).clamp(
        f.rect.top,
        f.rect.bottom - tp.height,
      );
      tp.paint(canvas, Offset(lx, ly.toDouble()));
    }
  }

  /// Boxed legend with a colored line swatch beside each function label.
  void _legend(Canvas canvas, BRect rect, List<Color> colors) {
    final labelPainters = <TextPainter>[];
    var maxWidth = 0.0;
    for (var s = 0; s < labels.length && s < colors.length; s++) {
      final label = labels[s];
      final tp = TextPainter(
        text: TextSpan(
          text: label ?? '',
          style: const TextStyle(
            color: Color(0xFF374151),
            fontSize: legendSize,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.max(60, rect.width - 90));
      labelPainters.add(tp);
      if (label != null && label.trim().isNotEmpty) {
        maxWidth = math.max(maxWidth, tp.width);
      }
    }
    if (maxWidth == 0) return;

    const rowHeight = 20.0, swatchWidth = 22.0, padding = 7.0;
    final visibleCount = labels
        .where((l) => l != null && l.trim().isNotEmpty)
        .length;
    final boxRect = Rect.fromLTWH(
      rect.right - maxWidth - swatchWidth - padding * 3,
      rect.top + padding,
      maxWidth + swatchWidth + padding * 3,
      visibleCount * rowHeight + padding,
    );

    // Background + border.
    canvas.drawRRect(
      RRect.fromRectAndRadius(boxRect, const Radius.circular(5)),
      Paint()..color = const Color(0xE0FFFFFF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boxRect, const Radius.circular(5)),
      Paint()
        ..color = const Color(0xFFD1D5DB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    var row = 0;
    for (var s = 0; s < labelPainters.length; s++) {
      final label = labels[s];
      if (label == null || label.trim().isEmpty) continue;
      final y = boxRect.top + padding / 2 + row * rowHeight + rowHeight / 2;
      final swatchColor = s < colors.length ? colors[s] : color;
      canvas.drawLine(
        Offset(boxRect.left + padding, y),
        Offset(boxRect.left + padding + swatchWidth - 4, y),
        Paint()
          ..color = swatchColor
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
      labelPainters[s].paint(
        canvas,
        Offset(
          boxRect.left + padding + swatchWidth,
          y - labelPainters[s].height / 2,
        ),
      );
      row++;
    }
  }

  @override
  bool shouldRepaint(PlotPainter old) =>
      !identical(old.geometry, geometry) ||
      old.color != color ||
      old.axisColor != axisColor ||
      old.extraColors.length != extraColors.length ||
      Iterable<int>.generate(extraColors.length)
          .any((i) => old.extraColors[i] != extraColors[i]);
}
