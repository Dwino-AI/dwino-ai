import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/spooky_motion.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

const double _tau = 2 * math.pi;

/// The drawn icons of the spooky navigation. Each one is alive in its own way.
enum SpookyGlyphKind {
  /// A haunted house whose window flickers.
  house,

  /// An eye that looks around and blinks.
  eye,

  /// A flame that sways.
  flame,

  /// A potion flask with rising bubbles.
  flask,
}

/// An animated line icon for the spooky navigation. It takes its colour and size from the surrounding [IconTheme],
/// so it works in both the side panel and the bottom bar. An [active] glyph is filled with ember colour and glows.
class SpookyNavGlyph extends StatefulWidget {
  final SpookyGlyphKind kind;
  final bool active;
  const SpookyNavGlyph(this.kind, {super.key, this.active = false});

  @override
  State<SpookyNavGlyph> createState() => _SpookyNavGlyphState();
}

class _SpookyNavGlyphState extends State<SpookyNavGlyph> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0.05);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = IconTheme.of(context);
    final size = theme.size ?? 24;
    final color = theme.color ?? c.textSecondary;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        // Own layer, so the small animation does not repaint the whole bar or panel.
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _GlyphPainter(
              _controller,
              widget.kind,
              color,
              c.brand,
              c.warning,
              c.surfaceSunken,
              widget.active,
              spookyStill(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final Animation<double> t;
  final SpookyGlyphKind kind;
  final Color line;
  final Color ember;
  final Color hot;
  final Color pupil;
  final bool active;
  final bool still;

  _GlyphPainter(this.t, this.kind, this.line, this.ember, this.hot, this.pupil, this.active, this.still)
    : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final v = still ? 0.0 : t.value;
    Offset u(double x, double y) => Offset(x * s, y * s);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, s * 0.075)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final glow = Paint()
      ..color = ember.withValues(alpha: 0.7)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.2);
    // Candle-like brightness; steady when motion is reduced.
    final flick = still ? spookyStillGlow : spookyFlicker(v, loopSeconds: 6);

    switch (kind) {
      case SpookyGlyphKind.house:
        final house = Path()
          ..moveTo(u(0.14, 0.94).dx, u(0.14, 0.94).dy)
          ..lineTo(u(0.14, 0.52).dx, u(0.14, 0.52).dy)
          ..lineTo(u(0.5, 0.14).dx, u(0.5, 0.14).dy)
          ..lineTo(u(0.86, 0.52).dx, u(0.86, 0.52).dy)
          ..lineTo(u(0.86, 0.94).dx, u(0.86, 0.94).dy)
          ..close();
        if (active) canvas.drawPath(house, glow);
        canvas.drawPath(house, stroke);
        // Crooked chimney.
        canvas.drawLine(u(0.68, 0.3), u(0.68, 0.12), stroke);
        // Door arch.
        final door = Path()
          ..moveTo(u(0.4, 0.94).dx, u(0.4, 0.94).dy)
          ..lineTo(u(0.4, 0.78).dx, u(0.4, 0.78).dy)
          ..arcToPoint(u(0.6, 0.78), radius: Radius.circular(s * 0.1))
          ..lineTo(u(0.6, 0.94).dx, u(0.6, 0.94).dy);
        canvas.drawPath(door, stroke..strokeWidth = stroke.strokeWidth * 0.8);
        // The window: always flickering a little, brighter when this page is open.
        // Standing still, the window burns steadily at the still brightness (at least 70 percent).
        final lit = active ? 1.0 : 0.55;
        canvas.drawRect(
          Rect.fromCenter(center: u(0.5, 0.56), width: s * 0.17, height: s * 0.17),
          Paint()..color = Color.lerp(line, hot, 0.8)!.withValues(alpha: still ? spookyStillGlow : flick * lit),
        );
      case SpookyGlyphKind.eye:
        // Gaze drifts, and the lid closes briefly three times per loop.
        final f = (v * 3) % 1;
        final blink = (1 - ((f - 0.95).abs() / 0.05)).clamp(0.0, 1.0);
        final open = 1 - blink * 0.9;
        final almond = Path()
          ..moveTo(u(0.04, 0.5).dx, u(0.04, 0.5).dy)
          ..quadraticBezierTo(
            u(0.5, 0.5 - 0.46 * open).dx,
            u(0.5, 0.5 - 0.46 * open).dy,
            u(0.96, 0.5).dx,
            u(0.96, 0.5).dy,
          )
          ..quadraticBezierTo(
            u(0.5, 0.5 + 0.46 * open).dx,
            u(0.5, 0.5 + 0.46 * open).dy,
            u(0.04, 0.5).dx,
            u(0.04, 0.5).dy,
          );
        if (active) canvas.drawPath(almond, glow);
        canvas.drawPath(almond, stroke);
        if (open > 0.4) {
          final g =
              Offset(math.sin(_tau * v * 2) * 0.12 + math.sin(_tau * v * 5) * 0.03, math.sin(_tau * v * 3) * 0.04) * s;
          canvas.save();
          canvas.clipPath(almond);
          final c = u(0.5, 0.5) + g;
          canvas.drawCircle(c, s * 0.2, Paint()..color = active ? ember : line.withValues(alpha: 0.9));
          // A slit pupil, like a cat's.
          canvas.drawOval(
            Rect.fromCenter(center: c, width: s * 0.07, height: s * 0.26 * open),
            Paint()..color = pupil.withValues(alpha: 0.9),
          );
          canvas.restore();
        }
      case SpookyGlyphKind.flame:
        final sway = math.sin(_tau * v * 3) * s * 0.07;
        final lift = 0.9 + 0.1 * math.sin(_tau * v * 7) * math.sin(_tau * v * 5);
        Path drop(double scale, double sw) {
          final w = s * 0.8 * scale, h = s * 0.9 * scale * lift;
          final bx = s / 2, by = s * 0.96;
          return Path()
            ..moveTo(bx, by)
            ..cubicTo(bx - w * 0.6, by, bx - w * 0.55, by - h * 0.5, bx + sw, by - h)
            ..cubicTo(bx + w * 0.55, by - h * 0.5, bx + w * 0.6, by, bx, by)
            ..close();
        }
        final outer = drop(1, sway);
        if (active) {
          canvas.drawPath(outer, glow);
          canvas.drawPath(outer, Paint()..color = ember.withValues(alpha: 0.85));
        }
        canvas.drawPath(outer, stroke);
        canvas.drawPath(drop(0.45, sway * 0.5), Paint()..color = active ? hot : line.withValues(alpha: 0.8));
      case SpookyGlyphKind.flask:
        final body = Path()
          ..moveTo(u(0.38, 0.1).dx, u(0.38, 0.1).dy)
          ..lineTo(u(0.38, 0.4).dx, u(0.38, 0.4).dy)
          ..lineTo(u(0.13, 0.83).dx, u(0.13, 0.83).dy)
          ..quadraticBezierTo(u(0.08, 0.95).dx, u(0.08, 0.95).dy, u(0.22, 0.95).dx, u(0.22, 0.95).dy)
          ..lineTo(u(0.78, 0.95).dx, u(0.78, 0.95).dy)
          ..quadraticBezierTo(u(0.92, 0.95).dx, u(0.92, 0.95).dy, u(0.87, 0.83).dx, u(0.87, 0.83).dy)
          ..lineTo(u(0.62, 0.4).dx, u(0.62, 0.4).dy)
          ..lineTo(u(0.62, 0.1).dx, u(0.62, 0.1).dy);
        if (active) canvas.drawPath(body, glow);
        // Liquid with a rocking surface, clipped to the flask.
        canvas.save();
        canvas.clipPath(Path.from(body)..close());
        final surface = 0.62 + 0.02 * math.sin(_tau * v * 4);
        canvas.drawRect(
          Rect.fromLTRB(0, surface * s, s, s),
          Paint()..color = (active ? ember : line).withValues(alpha: active ? 0.85 : 0.4),
        );
        // Bubbles rise from the bottom, sway and fade out at the surface.
        for (var i = 0; i < 3; i++) {
          final rise = (v * (2 + i) + i * 0.33) % 1;
          final y = 0.92 - rise * (0.92 - surface);
          final x = 0.38 + 0.12 * i + 0.03 * math.sin(_tau * (v * 6 + i));
          canvas.drawCircle(
            u(x, y),
            s * (0.035 + 0.015 * i),
            // Fade in at the bottom and out at the surface, so a bubble never pops in or out.
            Paint()..color = (active ? hot : line).withValues(alpha: 0.9 * math.sin(math.pi * rise)),
          );
        }
        canvas.restore();
        canvas.drawPath(body, stroke);
        canvas.drawLine(u(0.31, 0.1), u(0.69, 0.1), stroke);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind ||
      old.line != line ||
      old.ember != ember ||
      old.hot != hot ||
      old.pupil != pupil ||
      old.active != active ||
      old.still != still;
}

/// Free height under which the panel scenery draws nothing.
const double spookySceneryMinHeight = 90;

/// Width under which the panel scenery draws nothing. The folded panel (72 px) is wide enough for the reduced scene.
const double spookySceneryMinWidth = 56;

/// The lower part of the spooky side panel: a small graveyard with a crooked dead tree whose branch holds a swinging
/// lantern, mist drifting along the ground and a few embers. It fills the space under the menu items. Everything is
/// drawn; it stands still when reduced motion is on.
class SpookyPanelScenery extends StatefulWidget {
  const SpookyPanelScenery({super.key});

  @override
  State<SpookyPanelScenery> createState() => _SpookyPanelSceneryState();
}

class _SpookyPanelSceneryState extends State<SpookyPanelScenery> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0.08);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = spookyStill(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        // Nothing is drawn (and nothing ticks into a layer) when the space is too small for the scene.
        child: LayoutBuilder(
          builder: (context, box) {
            final fits = box.maxHeight >= spookySceneryMinHeight && box.maxWidth >= spookySceneryMinWidth;
            if (!fits) return const SizedBox.shrink();
            return RepaintBoundary(
              child: CustomPaint(
                painter: _SceneryPainter(
                  _controller,
                  line: c.outline,
                  ground: c.surfaceSunken,
                  ember: c.brand,
                  hot: c.warning,
                  still: still,
                ),
                size: box.biggest,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SceneryPainter extends CustomPainter {
  final Animation<double> t;
  final Color line;
  final Color ground;
  final Color ember;
  final Color hot;
  final bool still;
  _SceneryPainter(
    this.t, {
    required this.line,
    required this.ground,
    required this.ember,
    required this.hot,
    required this.still,
  }) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // Draw into the lower part only, and give up when there is no room to look good.
    final h = math.min(size.height, 330.0);
    if (h < 90) return;
    final top = size.height - h;
    // Standing still: the lantern hangs straight and burns steadily, mist and embers rest.
    final v = still ? 0.08 : t.value;
    final wide = w > 150;
    final base = size.height - 6;
    final outline = Paint()
      ..color = line.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = ground;

    // Dead tree on the left, with a branch that reaches out over the path.
    if (wide && h > 200) {
      final tx = w * 0.2;
      final treeTop = top + h * 0.12;
      final trunk = Path()
        ..moveTo(tx - 7, base)
        ..quadraticBezierTo(tx - 4, base - h * 0.35, tx - 9, base - h * 0.55)
        ..quadraticBezierTo(tx - 4, treeTop + h * 0.1, tx + 2, treeTop)
        ..quadraticBezierTo(tx + 5, base - h * 0.5, tx + 8, base - h * 0.45)
        ..quadraticBezierTo(tx + 6, base - h * 0.2, tx + 9, base)
        ..close();
      canvas.drawPath(trunk, fill);
      canvas.drawPath(trunk, outline);
      final branchEnd = Offset(w * 0.62, treeTop + h * 0.2);
      Path branch(Offset from, Offset to, double bend) => Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo((from.dx + to.dx) / 2, math.min(from.dy, to.dy) - bend, to.dx, to.dy);
      final main = branch(Offset(tx, treeTop + h * 0.25), branchEnd, 26);
      canvas.drawPath(main, outline..strokeWidth = 2.2);
      canvas.drawPath(
        branch(Offset(tx - 6, treeTop + h * 0.38), Offset(tx - w * 0.14, treeTop + h * 0.22), 14),
        outline..strokeWidth = 1.6,
      );
      canvas.drawPath(
        branch(Offset(tx + 1, treeTop + h * 0.08), Offset(tx + w * 0.16, treeTop - h * 0.02), 10),
        outline..strokeWidth = 1.4,
      );
      outline.strokeWidth = 1.2;

      // The lantern hangs from the end of the branch and swings.
      final angle = still ? 0.0 : 0.14 * math.sin(_tau * v * 3) + 0.04 * math.sin(_tau * v * 8);
      final string = h * 0.1;
      canvas.save();
      canvas.translate(branchEnd.dx, branchEnd.dy);
      canvas.rotate(angle);
      canvas.drawLine(Offset.zero, Offset(0, string), outline);
      final lantern = Rect.fromLTWH(-7, string, 14, 20);
      final flick = still ? spookyStillGlow : spookyFlicker(v, loopSeconds: 12);
      canvas.drawCircle(
        lantern.center,
        46,
        Paint()
          ..shader = RadialGradient(
            colors: [
              ember.withValues(alpha: 0.35 * flick),
              ember.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: lantern.center, radius: 46)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lantern, const Radius.circular(3)),
        Paint()..color = hot.withValues(alpha: 0.55 + 0.4 * flick),
      );
      canvas.drawRRect(RRect.fromRectAndRadius(lantern, const Radius.circular(3)), outline);
      canvas.drawLine(Offset(-5, string - 3), Offset(5, string - 3), outline);
      canvas.restore();
    }

    // Tombstones along the ground: arched, tilted a little, some with a cross, drawn back to front.
    final count = wide ? 5 : 2;
    for (var i = 0; i < count; i++) {
      final n = spookyNoise(i + 40);
      // The folded panel gets two small stones that do not touch.
      final tw = wide ? 22.0 + 10 * n : 14.0 + 6 * n;
      final th = (wide ? 30.0 : 26.0) + 22 * spookyNoise(i + 60);
      final cx = wide ? w * (0.1 + 0.8 * (i + 0.5) / count) : w * (0.27 + 0.46 * i);
      final y = base - 6 * spookyNoise(i + 70) * (i % 2);
      canvas.save();
      canvas.translate(cx, y);
      canvas.rotate((spookyNoise(i + 80) - 0.5) * 0.22);
      final stone = Path()
        ..moveTo(-tw / 2, 0)
        ..lineTo(-tw / 2, -th + tw / 2)
        ..arcToPoint(Offset(tw / 2, -th + tw / 2), radius: Radius.circular(tw / 2))
        ..lineTo(tw / 2, 0)
        ..close();
      canvas.drawPath(stone, fill);
      canvas.drawPath(stone, outline);
      if (i % 2 == 0) {
        canvas.drawLine(Offset(0, -th * 0.72), Offset(0, -th * 0.34), outline);
        canvas.drawLine(Offset(-tw * 0.22, -th * 0.6), Offset(tw * 0.22, -th * 0.6), outline);
      } else {
        // A crack.
        canvas.drawPath(
          Path()
            ..moveTo(-tw * 0.1, -th * 0.8)
            ..lineTo(tw * 0.08, -th * 0.55)
            ..lineTo(-tw * 0.06, -th * 0.4),
          outline,
        );
      }
      canvas.restore();
    }

    // Mist: two soft bands that slide in opposite directions over the ground.
    for (var k = 0; k < 2; k++) {
      final dir = k == 0 ? 1 : -1;
      final cx = w * (0.5 + 0.35 * dir * math.sin(_tau * v * (k + 1)));
      final rect = Rect.fromCenter(center: Offset(cx, base - 10 - k * 14), width: w * 1.1, height: 40);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              line.withValues(alpha: 0.2 - 0.06 * k),
              line.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }

    // Embers drifting up from the ground.
    for (var i = 0; i < 6; i++) {
      final cycles = 2 + i % 3;
      final rise = (v * cycles + i * 0.41) % 1;
      final x = w * ((i * 0.37 + 0.1) % 1) + 4 * math.sin(_tau * (v * cycles * 2 + i));
      final y = base - rise * h * 0.7;
      final a = math.sin(math.pi * rise);
      canvas.drawCircle(Offset(x, y), 1.3, Paint()..color = ember.withValues(alpha: 0.7 * a));
    }
  }

  @override
  bool shouldRepaint(_SceneryPainter old) =>
      old.line != line || old.ground != ground || old.ember != ember || old.hot != hot || old.still != still;
}
