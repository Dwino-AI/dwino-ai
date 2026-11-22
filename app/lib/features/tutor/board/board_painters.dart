// Painters for committed ink and the stroke being drawn (design: board engine, rendering performance).
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:flutter/widgets.dart';

/// Resolves a stored colour: [kThemeInk] follows the theme's ink colour.
Color resolveBoardColor(int argb, Color themeInk) => argb == kThemeInk ? themeInk : Color(argb);

/// One batch of consecutive strokes in z-order. Each stroke is one [Path], with no `saveLayer`.
class StrokesPainter extends CustomPainter {
  final List<InkStroke> strokes;
  final Color themeInk;
  const StrokesPainter(this.strokes, this.themeInk);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in strokes) {
      paint
        ..color = resolveBoardColor(s.argb, themeInk)
        ..strokeWidth = s.width;
      paintStroke(canvas, s.points, paint);
    }
  }

  @override
  bool shouldRepaint(StrokesPainter old) {
    if (old.themeInk != themeInk || old.strokes.length != strokes.length) return true;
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
  final Color themeInk;
  final Color eraserColor;
  LiveStrokePainter({required this.live, required this.themeInk, required this.eraserColor}) : super(repaint: live);

  @override
  void paint(Canvas canvas, Size size) {
    final s = live.value;
    if (s == null || s.points.isEmpty) return;
    if (s.tool == BoardTool.eraser) {
      final p = s.points.last;
      canvas.drawCircle(
        Offset(p.x, p.y),
        BoardTools.eraserRadius,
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
      ..color = resolveBoardColor(s.argb, themeInk)
      ..strokeWidth = BoardTools.penWidth;
    paintStroke(canvas, s.points, paint);
  }

  @override
  bool shouldRepaint(LiveStrokePainter old) => old.themeInk != themeInk || old.eraserColor != eraserColor;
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
        text: TextSpan(text: m.label, style: TextStyle(fontSize: labelSize, color: labelColor)),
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

/// A sampled plot: axes where they fall inside the range, then the curve. Coordinates are board units.
class PlotPainter extends CustomPainter {
  final PlotGeometry geometry;
  final Color color;
  final Color axisColor;
  const PlotPainter(this.geometry, this.color, this.axisColor);

  static const double curveWidth = 3;
  static const double axisWidth = 1.5;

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
    final curve = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = curveWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final line in geometry.polylines) {
      final path = Path()..moveTo(line.first.x, line.first.y);
      for (var i = 1; i < line.length; i++) {
        path.lineTo(line[i].x, line[i].y);
      }
      canvas.drawPath(path, curve);
    }
  }

  @override
  bool shouldRepaint(PlotPainter old) =>
      !identical(old.geometry, geometry) || old.color != color || old.axisColor != axisColor;
}
