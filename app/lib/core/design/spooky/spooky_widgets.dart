import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/spooky_motion.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:flutter/material.dart';

const double _tau = 2 * math.pi;

/// The page behind the spooky home: drifting fog, a few rising embers, a cobweb in one corner and a dark vignette.
/// All of it is drawn, nothing is an image. It stands still when reduced motion is on.
class SpookyBackdrop extends StatefulWidget {
  final Widget child;
  const SpookyBackdrop({super.key, required this.child});

  @override
  State<SpookyBackdrop> createState() => _SpookyBackdropState();
}

class _SpookyBackdropState extends State<SpookyBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // A smaller cobweb on a Compact_Window; read from the MediaQuery, so it changes in the next frame.
    final compact = context.windowSize.isCompact;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _MistPainter(
                  _controller,
                  fog: [c.outline, c.info, c.brand],
                  ember: c.brand,
                  web: c.outline,
                  shade: c.surfaceSunken,
                  compact: compact,
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _MistPainter extends CustomPainter {
  final Animation<double> t;
  final List<Color> fog;
  final Color ember;
  final Color web;
  final Color shade;
  final bool compact;

  _MistPainter(
    this.t, {
    required this.fog,
    required this.ember,
    required this.web,
    required this.shade,
    required this.compact,
  }) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final v = t.value;
    final reach = math.max(size.width, size.height) * 0.6;

    // Fog: three soft blobs that drift on loops of different length.
    final alphas = [0.13, 0.07, 0.09];
    for (var k = 0; k < fog.length; k++) {
      final phase = k / fog.length;
      final cx = size.width * (0.5 + 0.38 * math.sin(_tau * (v * (k + 1) + phase)));
      final cy = size.height * (0.45 + 0.3 * math.cos(_tau * (v * (k + 2) + phase * 2)));
      final shader = RadialGradient(
        colors: [
          fog[k].withValues(alpha: alphas[k]),
          fog[k].withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: reach));
      canvas.drawRect(rect, Paint()..shader = shader);
    }

    // Embers rise slowly, sway a little and fade in and out.
    for (var i = 0; i < 16; i++) {
      final cycles = 2 + i % 4;
      final rise = (v * cycles + i * 0.37) % 1;
      final x = size.width * (((i * 0.618) % 1) + 0.025 * math.sin(_tau * (v * cycles * 3 + i)));
      final y = size.height * (1 - rise);
      final a = math.sin(math.pi * rise);
      final r = 1.2 + (i % 3) * 0.6;
      canvas.drawCircle(Offset(x, y), r * 3.2, Paint()..color = ember.withValues(alpha: 0.10 * a));
      canvas.drawCircle(Offset(x, y), r, Paint()..color = ember.withValues(alpha: 0.65 * a));
    }

    _cobweb(
      canvas,
      Offset(size.width, 0),
      compact ? math.min(150, size.shortestSide * 0.4) : math.min(300, size.shortestSide * 0.75),
    );

    // Vignette, so the edges fall into the dark.
    final vignette = RadialGradient(
      radius: 0.95,
      colors: [shade.withValues(alpha: 0), shade.withValues(alpha: 0.7)],
      stops: const [0.55, 1],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = vignette);
  }

  void _cobweb(Canvas canvas, Offset corner, double radius) {
    final paint = Paint()
      ..color = web.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const spokes = 6;
    // Spokes fan from the corner across the quarter that faces into the page.
    Offset at(int s, double r) {
      final a = math.pi / 2 + (math.pi / 2) * s / (spokes - 1);
      return corner + Offset(math.cos(a) * r, math.sin(a) * r);
    }

    for (var s = 0; s < spokes; s++) {
      canvas.drawLine(corner, at(s, radius), paint);
    }
    for (var ring = 1; ring <= 6; ring++) {
      final r = radius * ring / 6;
      final path = Path()..moveTo(at(0, r).dx, at(0, r).dy);
      for (var s = 1; s < spokes; s++) {
        // Each strand sags towards the corner, like silk under its own weight.
        final from = at(s - 1, r);
        final to = at(s, r);
        final mid = Offset.lerp(from, to, 0.5)!;
        final sag = Offset.lerp(mid, corner, 0.18)!;
        path.quadraticBezierTo(sag.dx, sag.dy, to.dx, to.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_MistPainter old) =>
      old.fog != fog || old.ember != ember || old.web != web || old.shade != shade || old.compact != compact;
}

/// A section heading in the gothic face with a flickering ember glow, like a candle in a draught, over three claw
/// scratches.
class SpookyHeading extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const SpookyHeading(this.text, {super.key, this.style});

  @override
  State<SpookyHeading> createState() => _SpookyHeadingState();
}

class _SpookyHeadingState extends State<SpookyHeading> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0.1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = widget.style ?? Theme.of(context).textTheme.titleSmall!;
    final still = spookyStill(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final glow = still ? spookyStillGlow : spookyFlicker(_controller.value, loopSeconds: 12);
              return Text(
                widget.text,
                style: base.copyWith(
                  shadows: [
                    Shadow(
                      color: c.brand.withValues(alpha: 0.6 * glow),
                      blurRadius: 4 + 12 * glow,
                    ),
                    Shadow(
                      color: c.brand.withValues(alpha: 0.25 * glow),
                      blurRadius: 22 * glow,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: DwinoSpacing.xs),
        ExcludeSemantics(
          child: CustomPaint(size: const Size(34, 10), painter: _ScratchPainter(c.brand.withValues(alpha: 0.8))),
        ),
      ],
    );
  }
}

class _ScratchPainter extends CustomPainter {
  final Color color;
  _ScratchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // Three slanted strokes that taper: thick at the top, a hair at the end.
    for (var i = 0; i < 3; i++) {
      final x = 2.0 + i * 10;
      final path = Path()
        ..moveTo(x, 0)
        ..quadraticBezierTo(x + 3, size.height * 0.5, x + 8, size.height);
      canvas.drawPath(path, paint..strokeWidth = 2.2 - i * 0.6);
    }
  }

  @override
  bool shouldRepaint(_ScratchPainter old) => old.color != color;
}

/// A companion tool as a small creature: a ghost, a coffin, a pumpkin or a bat. The silhouette holds the icon and the
/// label sits under it. Each moves its own way (the ghost floats, the bat flaps, the pumpkin flickers, the coffin
/// creaks) and shakes and glows when hovered or focused.
class SpookyToolChip extends StatefulWidget {
  final SpookyKind kind;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Offsets the motion, so a row of chips does not move in step.
  final int index;
  const SpookyToolChip({
    super.key,
    required this.kind,
    required this.icon,
    required this.label,
    required this.onTap,
    this.index = 0,
  });

  @override
  State<SpookyToolChip> createState() => _SpookyToolChipState();
}

class _SpookyToolChipState extends State<SpookyToolChip> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  bool _hover = false;
  bool _focus = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// All silhouettes share one height, so the labels under them line up.
  Size _size(double scale) =>
      Size(switch (widget.kind) {
        SpookyKind.ghost => 82,
        SpookyKind.coffin => 74,
        SpookyKind.pumpkin => 98,
        SpookyKind.bat => 116,
      }, 90) *
      scale;

  /// Where the icon sits in the silhouette, as a vertical shift from the centre.
  double get _iconShift => switch (widget.kind) {
    SpookyKind.ghost => 12,
    SpookyKind.bat => 4,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lit = _hover || _focus;
    final reduced = spookyStill(context);
    final shape = SilhouetteBorder(
      widget.kind,
      side: BorderSide(color: lit ? c.brand : c.outline, width: lit ? 2 : 1.5),
    );
    final phase = widget.index * 0.25;
    // Smaller drawings on a Compact_Window. Every kind scales by the same factor, so they still share one height.
    final scale = context.windowSize.isCompact ? 0.8 : 1.0;
    final size = _size(scale);
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: widget.onTap,
        onHover: (v) => setState(() => _hover = v),
        onFocusChange: (v) => setState(() => _focus = v),
        // The silhouette is lit instead of rippled, because a ripple would fill the rectangle around it.
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        borderRadius: BorderRadius.circular(DwinoRadius.sm),
        // The hit area is at least 48x48, also when the drawing is smaller.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: DwinoLayout.minTarget, minHeight: DwinoLayout.minTarget),
          child: Padding(
            padding: const EdgeInsets.all(DwinoSpacing.xs),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: 96 * scale),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) {
                        final v = _controller.value + phase;
                        var dx = 0.0, dy = 0.0, angle = 0.0, sx = 1.0, sy = 1.0, glow = 0.0;
                        // Standing still: a fixed pose, all creatures level, the pumpkin steadily lit.
                        if (reduced) {
                          glow = widget.kind == SpookyKind.pumpkin ? spookyStillGlow : 0.0;
                        } else {
                          switch (widget.kind) {
                            case SpookyKind.ghost:
                              dy = 5 * math.sin(_tau * v);
                              dx = 2 * math.sin(_tau * v * 2);
                            case SpookyKind.bat:
                              sx = 1 + 0.07 * math.sin(_tau * v * 12);
                              sy = 1 - 0.04 * math.sin(_tau * v * 12);
                              dy = 2.5 * math.sin(_tau * v * 2);
                            case SpookyKind.coffin:
                              angle = 0.03 * math.sin(_tau * v * 2);
                            case SpookyKind.pumpkin:
                              glow = (spookyFlicker(v % 1, loopSeconds: 6) - 0.35) / 0.65;
                              sy = 1 + 0.015 * math.sin(_tau * v * 3);
                          }
                          if (lit) dx += 1.6 * math.sin(_tau * _controller.value * 30);
                        }
                        return Transform.translate(
                          offset: Offset(dx, dy),
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..rotateZ(angle)
                              ..scaleByDouble(sx, sy, 1, 1),
                            child: AnimatedContainer(
                              duration: DwinoMotion.resolve(context, DwinoMotion.fast),
                              width: size.width,
                              height: size.height,
                              decoration: ShapeDecoration(
                                color: Color.lerp(c.surfaceRaised, c.brand, 0.14 * glow) ?? c.surfaceRaised,
                                shape: shape,
                                shadows: [
                                  BoxShadow(
                                    color: c.brand.withValues(alpha: (lit ? 0.5 : 0.12) + 0.2 * glow),
                                    blurRadius: lit ? 22 : 12,
                                  ),
                                ],
                              ),
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (widget.kind == SpookyKind.ghost)
                            Positioned(
                              top: 16 * scale,
                              left: 0,
                              right: 0,
                              child: ExcludeSemantics(
                                child: AnimatedBuilder(
                                  animation: _controller,
                                  builder: (context, _) => CustomPaint(
                                    size: Size(82 * scale, 24 * scale),
                                    painter: _GhostEyesPainter(
                                      _controller.value + phase,
                                      lit: lit,
                                      still: reduced,
                                      eye: c.textPrimary,
                                      glow: c.brand,
                                      pupil: c.surfaceSunken,
                                      scale: scale,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Transform.translate(
                            offset: Offset(0, _iconShift * scale),
                            child: Icon(
                              widget.icon,
                              size: (widget.kind == SpookyKind.ghost ? 28 : 32) * scale,
                              color: lit ? c.brandText : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: DwinoSpacing.sm),
                  Text(widget.label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two hollow eyes for the ghost. The pupils wander and glance around, the lids blink now and then, and when the chip
/// is lit the eyes widen, glow and stare straight out. With reduced motion they stay open and still.
class _GhostEyesPainter extends CustomPainter {
  final double t;
  final bool lit;
  final bool still;
  final Color eye;
  final Color glow;
  final Color pupil;
  final double scale;
  _GhostEyesPainter(
    this.t, {
    this.scale = 1,
    required this.lit,
    required this.still,
    required this.eye,
    required this.glow,
    required this.pupil,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final v = still ? 0.0 : t;
    // Gaze: a slow drift with quicker flicks on top. A lit ghost looks straight at you.
    final gx = lit ? 0.0 : (math.sin(_tau * v * 2) * 0.75 + math.sin(_tau * v * 7) * 0.25);
    final gy = (lit || still) ? 0.0 : math.sin(_tau * v * 3 + 1) * 0.4;
    // Blink three times per loop, each over a short stretch.
    final f = (v * 3) % 1;
    final blink = still ? 0.0 : (1 - ((f - 0.96).abs() / 0.04)).clamp(0.0, 1.0);
    final open = 1 - blink * 0.92;
    final rx = (lit ? 8.0 : 6.5) * scale;
    final ry = (lit ? 10.5 : 8.5) * scale * open;
    final gap = size.width * 0.17;
    for (final side in [-1, 1]) {
      final center = Offset(size.width / 2 + side * gap, size.height / 2);
      final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
      if (lit) {
        canvas.drawOval(
          rect.inflate(5),
          Paint()
            ..color = glow.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      // A slightly tilted socket: the outer corners sit lower, which gives the face a hollow, sad look.
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(side * 0.12);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawOval(rect, Paint()..color = lit ? Color.lerp(eye, glow, 0.55)! : eye.withValues(alpha: 0.92));
      final pr = rx * 0.5;
      final pc = center + Offset(gx * (rx - pr) * 0.9, gy * (ry - pr).clamp(0, 99) * 0.9);
      if (open > 0.3) {
        canvas.save();
        canvas.clipPath(Path()..addOval(rect));
        canvas.drawCircle(pc, pr, Paint()..color = pupil);
        canvas.drawCircle(pc + Offset(-pr * 0.3, -pr * 0.3), pr * 0.28, Paint()..color = eye);
        canvas.restore();
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GhostEyesPainter old) =>
      old.t != t ||
      old.scale != scale ||
      old.lit != lit ||
      old.still != still ||
      old.eye != eye ||
      old.glow != glow ||
      old.pupil != pupil;
}

/// A list row on a torn-edged card. Its shape depends on [index] (which corner is cut, how big, where the teeth
/// fall), so a column of rows does not repeat. Faint wisps drift through the middle, which stays busy on wide
/// screens. The row rises out of the fog when it first appears and glows when hovered or focused.
class SpookyCard extends StatefulWidget {
  final Widget child;
  final int index;

  /// Space around the card; the default keeps a side margin for cards placed directly in a page.
  final EdgeInsetsGeometry margin;
  const SpookyCard({
    super.key,
    required this.child,
    this.index = 0,
    this.margin = const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.xs),
  });

  @override
  State<SpookyCard> createState() => _SpookyCardState();
}

class _SpookyCardState extends State<SpookyCard> {
  bool _lit = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = widget.index;
    final shape = JaggedBorder(
      side: BorderSide(color: _lit ? c.brand : c.hairline, width: _lit ? 1.5 : 1),
      seed: i,
      cutRight: i % 3 == 1,
      chamfer: 8 + 6 * spookyNoise(i + 5),
      toothDepth: 5 + 5 * spookyNoise(i + 11),
      toothWidth: 14 + 10 * spookyNoise(i + 23),
    );
    final delay = math.min(i, 8) * 70;
    final total = 380 + delay;
    final card = MouseRegion(
      onEnter: (_) => setState(() => _lit = true),
      onExit: (_) => setState(() => _lit = false),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (v) => setState(() => _lit = v),
        child: AnimatedContainer(
          duration: DwinoMotion.resolve(context, DwinoMotion.fast),
          margin: widget.margin,
          decoration: ShapeDecoration(
            color: c.surfaceRaised,
            shape: shape,
            shadows: [BoxShadow(color: c.brand.withValues(alpha: _lit ? 0.35 : 0), blurRadius: 18)],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _WispPainter(i, _lit ? c.brand : c.outline, _lit ? 0.5 : 0.28)),
                    ),
                  ),
                ),
                widget.child,
              ],
            ),
          ),
        ),
      ),
    );
    if (DwinoMotion.reduced(context)) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      ),
      child: card,
    );
  }
}

/// Wisps of ectoplasm: thin wavy lines that are brightest in the middle of the card and fade out towards both ends,
/// plus a few motes, so the empty middle of a wide row is not blank.
class _WispPainter extends CustomPainter {
  final int seed;
  final Color color;
  final double alpha;
  _WispPainter(this.seed, this.color, this.alpha);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final fade = LinearGradient(
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: alpha),
        color.withValues(alpha: 0),
      ],
      stops: const [0.18, 0.55, 0.95],
    ).createShader(Offset.zero & size);
    for (var k = 0; k < 3; k++) {
      final amp = h * (0.12 + 0.1 * spookyNoise(seed * 3 + k));
      final base = h * (0.3 + 0.2 * k);
      final freq = 1.2 + 1.6 * spookyNoise(seed * 5 + k + 40);
      final phase = _tau * spookyNoise(seed * 7 + k + 80);
      final path = Path();
      for (var x = 0.0; x <= w; x += 6) {
        final y = base + amp * math.sin(_tau * freq * x / w + phase) + amp * 0.4 * math.sin(_tau * freq * 2.3 * x / w);
        x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..shader = fade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 - 0.25 * k
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var m = 0; m < 7; m++) {
      final x = w * (0.3 + 0.4 * spookyNoise(seed * 11 + m));
      final y = h * (0.15 + 0.7 * spookyNoise(seed * 13 + m + 50));
      canvas.drawCircle(
        Offset(x, y),
        0.8 + 1.2 * spookyNoise(m + seed),
        Paint()..color = color.withValues(alpha: alpha * 1.4),
      );
    }
  }

  @override
  bool shouldRepaint(_WispPainter old) => old.seed != seed || old.color != color || old.alpha != alpha;
}

/// The New session button: a torn-edged slab with a breathing ember glow.
class SpookyFab extends StatefulWidget {
  final String label;
  final Widget icon;
  final VoidCallback? onPressed;
  const SpookyFab({super.key, required this.label, required this.icon, required this.onPressed});

  @override
  State<SpookyFab> createState() => _SpookyFabState();
}

class _SpookyFabState extends State<SpookyFab> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), reverse: true, restAt: 0.5);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const shape = ThornBorder();
    final still = spookyStill(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final v = still ? spookyStillGlow : Curves.easeInOut.transform(_controller.value);
          return DecoratedBox(
            decoration: ShapeDecoration(
              shape: shape,
              shadows: [
                BoxShadow(
                  color: c.brand.withValues(alpha: 0.25 + 0.3 * v),
                  blurRadius: 14 + 12 * v,
                ),
              ],
            ),
            child: child,
          );
        },
        child: FloatingActionButton.extended(
          heroTag: null,
          elevation: 0,
          focusElevation: 0,
          hoverElevation: 0,
          highlightElevation: 0,
          shape: shape,
          backgroundColor: c.brand,
          foregroundColor: c.onBrand,
          onPressed: widget.onPressed,
          icon: widget.icon,
          label: Text(widget.label),
        ),
      ),
    );
  }
}

/// Empty state of the spooky home: the icon sits inside a slowly turning ring of ragged ticks, like a summoning
/// seal, and breathes.
class SpookyEmptyState extends StatefulWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SpookyEmptyState({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  State<SpookyEmptyState> createState() => _SpookyEmptyStateState();
}

class _SpookyEmptyStateState extends State<SpookyEmptyState> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0.1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final still = spookyStill(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DwinoSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 132,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) {
                        final breath = still ? spookyStillGlow : 0.5 + 0.5 * math.sin(_tau * _controller.value * 10);
                        return CustomPaint(
                          painter: _SealPainter(_controller.value, c.brand, c.outline, breath),
                          child: Center(
                            child: Icon(
                              widget.icon,
                              size: 44,
                              color: c.brandText,
                              shadows: [Shadow(color: c.brand.withValues(alpha: 0.4 + 0.4 * breath), blurRadius: 14)],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: DwinoSpacing.lg),
              Text(widget.message, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
              if (widget.actionLabel != null && widget.onAction != null) ...[
                const SizedBox(height: DwinoSpacing.xl),
                FilledButton(
                  onPressed: widget.onAction,
                  style: FilledButton.styleFrom(shape: const JaggedBorder(chamfer: 8, toothDepth: 6)),
                  child: Text(widget.actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  final double t;
  final Color glow;
  final Color line;
  final double breath;
  _SealPainter(this.t, this.glow, this.line, this.breath);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glow.withValues(alpha: 0.10 + 0.12 * breath),
            glow.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    final ring = Paint()
      ..color = line.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, r, ring);
    canvas.drawCircle(center, r * 0.78, ring..color = line.withValues(alpha: 0.4));
    // Ragged ticks between the rings, turning slowly. Lengths vary so it looks scratched in, not stamped.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_tau * t);
    final tick = Paint()
      ..color = glow.withValues(alpha: 0.75)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    for (var i = 0; i < 24; i++) {
      final a = _tau * i / 24;
      final len = 3 + 6 * ((math.sin(i * 12.9898) * 43758.5453) % 1).abs();
      final from = Offset(math.cos(a), math.sin(a)) * (r * 0.8);
      final to = Offset(math.cos(a), math.sin(a)) * (r * 0.8 + len);
      canvas.drawLine(from, to, tick);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.t != t || old.breath != breath || old.glow != glow || old.line != line;
}

/// A panel fill with a ragged edge on one side, like torn parchment or a cave wall. [top] puts the edge on the top
/// side (for a bottom bar), otherwise it is on the right side (for a side panel).
class SpookyEdgeFrame extends StatelessWidget {
  final bool top;
  final Widget child;
  const SpookyEdgeFrame({super.key, this.top = false, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clipper = _RaggedClipper(top);
    return CustomPaint(
      foregroundPainter: _RaggedEdgePainter(clipper, c.brand.withValues(alpha: 0.55)),
      child: ClipPath(
        clipper: clipper,
        child: ColoredBox(color: c.surfaceRaised, child: child),
      ),
    );
  }
}

class _RaggedClipper extends CustomClipper<Path> {
  final bool top;
  _RaggedClipper(this.top);

  /// The ragged line alone, from one end of the edge to the other.
  Path edge(Size size) {
    const amp = 6.0;
    const step = 13.0;
    final length = top ? size.width : size.height;
    final n = math.max(2, (length / step).round());
    final path = Path();
    for (var i = 0; i <= n; i++) {
      final t = length * i / n;
      // Even points sit on the outline, odd points are pulled in by a varying amount.
      final inset = i.isEven ? 0.0 : amp * (0.4 + 0.6 * spookyNoise(i + 7));
      final pt = top ? Offset(t, inset) : Offset(size.width - inset, t);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path;
  }

  @override
  Path getClip(Size size) {
    final path = edge(size);
    if (top) {
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height);
    } else {
      path
        ..lineTo(0, size.height)
        ..lineTo(0, 0);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_RaggedClipper old) => old.top != top;
}

class _RaggedEdgePainter extends CustomPainter {
  final _RaggedClipper clipper;
  final Color color;
  _RaggedEdgePainter(this.clipper, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      clipper.edge(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  @override
  bool shouldRepaint(_RaggedEdgePainter old) => old.color != color || old.clipper.top != clipper.top;
}

/// A small flame that sways and flickers. Marks the current page in the navigation.
class SpookyFlame extends StatefulWidget {
  final double size;
  const SpookyFlame({super.key, this.size = 16});

  @override
  State<SpookyFlame> createState() => _SpookyFlameState();
}

class _SpookyFlameState extends State<SpookyFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    spookySyncLoop(_controller, spookyStill(context), restAt: 0.1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size * 1.3,
        child: CustomPaint(painter: _FlamePainter(_controller, c.brand, c.warning)),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  final Animation<double> t;
  final Color outer;
  final Color inner;
  _FlamePainter(this.t, this.outer, this.inner) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final sway = math.sin(_tau * v * 3) * size.width * 0.12;
    final lift = 0.88 + 0.12 * math.sin(_tau * v * 7 + 1) * math.sin(_tau * v * 5);
    Path drop(double scale, double sw) {
      final w = size.width * scale, h = size.height * scale * lift;
      final bx = size.width / 2, by = size.height;
      return Path()
        ..moveTo(bx, by)
        ..cubicTo(bx - w * 0.55, by, bx - w * 0.5, by - h * 0.5, bx + sw, by - h)
        ..cubicTo(bx + w * 0.5, by - h * 0.5, bx + w * 0.55, by, bx, by)
        ..close();
    }

    canvas.drawPath(
      drop(1, sway),
      Paint()
        ..color = outer
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(drop(0.62, sway * 0.6), Paint()..color = inner);
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.outer != outer || old.inner != inner;
}
