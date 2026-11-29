// Painters for committed ink and the stroke being drawn (design: board engine, rendering performance).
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

  factory BoardInkPalette.of(DwinoColors c) =>
      BoardInkPalette(ink: c.boardInk, blue: c.info, red: c.danger, green: c.success, orange: c.warning);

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
    if (old.palette != palette || old.strokes.length != strokes.length) return true;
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
      final mx = (pts[i].x + pts[i + 1].x) / 2, my = (pts[i].y + pts[i + 1].y) / 2;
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
  LiveStrokePainter({required this.live, required this.palette, required this.eraserColor}) : super(repaint: live);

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
  bool shouldRepaint(LiveStrokePainter old) => old.palette != palette || old.eraserColor != eraserColor;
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
      !identical(old.element, element) || old.color != color || old.labelColor != labelColor;
}

/// A sampled plot: axes where they fall inside the range, then the curves. Coordinates are board units.
/// [color] is the colour of the first function and [extraColors] those of the others; [labels] name the functions
/// in a small legend when the plot holds several.
class PlotPainter extends CustomPainter {
  final PlotGeometry geometry;
  final Color color;
  final Color axisColor;
  final List<Color> extraColors;
  final List<String?> labels;
  const PlotPainter(this.geometry, this.color, this.axisColor, {this.extraColors = const [], this.labels = const []});

  static const double curveWidth = 3;
  static const double axisWidth = 1.5;
  static const double legendSize = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final f = geometry.frame;
    final axis = Paint()
      ..color = axisColor
      ..strokeWidth = axisWidth;
    // The element sits at rect.topLeft, so draw in board space relative to it.
    canvas.translate(-f.rect.left, -f.rect.top);
    if (f.yMin <= 0 && f.yMax >= 0) {
      final y = f.toBoardY(0);
      canvas.drawLine(Offset(f.rect.left, y), Offset(f.rect.right, y), axis);
    }
    if (f.xMin <= 0 && f.xMax >= 0) {
      final x = f.toBoardX(0);
      canvas.drawLine(Offset(x, f.rect.top), Offset(x, f.rect.bottom), axis);
    }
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
    if (lines.length > 1) _legend(canvas, f.rect, colors);
  }

  void _legend(Canvas canvas, BRect rect, List<Color> colors) {
    var y = rect.top + 6;
    for (var s = 0; s < labels.length && s < colors.length; s++) {
      final label = labels[s];
      if (label == null || label.trim().isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: colors[s], fontSize: legendSize, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: rect.width / 2);
      painter.paint(canvas, Offset(rect.right - painter.width - 8, y));
      y += painter.height + 2;
    }
  }

  @override
  bool shouldRepaint(PlotPainter old) =>
      !identical(old.geometry, geometry) ||
      old.color != color ||
      old.axisColor != axisColor ||
      old.extraColors.length != extraColors.length ||
      Iterable<int>.generate(extraColors.length).any((i) => old.extraColors[i] != extraColors[i]);
}
