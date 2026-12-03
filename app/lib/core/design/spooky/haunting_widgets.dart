import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/haunting_logic.dart';
import 'package:dwino_ai/core/design/spooky/spooky_motion.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const double _tau = 2 * math.pi;

/// One loop of the ambient animation. Every periodic part uses whole cycles per loop, so the loop closes without a jump.
const double _loopSeconds = 24;

/// How long the one-time reveal of the results lasts.
const Duration _revealDuration = Duration(milliseconds: 2600);

/// Holds the haunting of a screen whose answers are not known to the page itself (the quiz player reports into it).
class HauntingController extends ValueNotifier<HauntingState> {
  HauntingController() : super(HauntingState.idle);

  bool _disposed = false;

  /// Sets [state] unless the controller is gone.
  void set(HauntingState state) {
    if (!_disposed) value = state;
  }

  /// Back to nothing, after the current frame. Safe to call while a widget is being removed.
  void resetLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) => set(HauntingState.idle));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Where the screen on show publishes its haunting, and where [HauntingLayer] reads it.
class HauntingBus {
  HauntingBus._();

  /// What the layer draws now.
  static final ValueNotifier<HauntingState> state = ValueNotifier(HauntingState.idle);

  /// Bumped to play the reveal again (the test panel).
  static final ValueNotifier<int> replay = ValueNotifier(0);

  /// The stage that published last. Only it may clear the bus.
  static Object? _owner;
}

/// Marks a screen of the spooky style as haunted, depending on [state]: the darker the dread, the more the whole page
/// area fills with shadow, cobwebs, watching eyes, a heartbeat and cracks; the lighter, the more warm light and fireflies.
/// When [HauntingState.finale] turns on, a one-time reveal that fits the mood plays.
///
/// The stage draws nothing itself. It publishes the state to the [HauntingLayer] of the app scaffold, so the effect
/// covers the whole page area (the part next to the navigation) and not only the centred content. In the standard style it does nothing. In debug
/// builds a test panel lets a developer drive the effect by hand.
class HauntingStage extends StatefulWidget {
  final HauntingState state;
  final Widget child;

  /// Shows the test panel. Only debug builds show it, whatever this says.
  final bool showTestPanel;

  const HauntingStage({super.key, required this.state, required this.child, this.showTestPanel = true});

  @override
  State<HauntingStage> createState() => _HauntingStageState();
}

class _HauntingStageState extends State<HauntingStage> {
  bool _testing = false;
  HauntingState _test = HauntingState.idle;

  HauntingState get _effective => _testing ? _test : widget.state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _publish();
  }

  @override
  void didUpdateWidget(HauntingStage old) {
    super.didUpdateWidget(old);
    _publish();
  }

  @override
  void dispose() {
    if (HauntingBus._owner == this) {
      // The layer may be building while this screen goes away.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (HauntingBus._owner != this) return;
        HauntingBus._owner = null;
        HauntingBus.state.value = HauntingState.idle;
      });
    }
    super.dispose();
  }

  /// Hands the state to the layer after this frame. A screen that is hidden behind another one (its tickers are off)
  /// or is not in the spooky style hands over nothing.
  void _publish() {
    final show = context.isSpooky && TickerMode.valuesOf(context).enabled;
    if (!show && HauntingBus._owner != this) return;
    if (show) HauntingBus._owner = this;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (HauntingBus._owner != this) return;
      final visible = mounted && context.isSpooky && TickerMode.valuesOf(context).enabled;
      if (!visible) HauntingBus._owner = null;
      HauntingBus.state.value = visible ? _effective : HauntingState.idle;
    });
  }

  void _setTest(HauntingState next) {
    setState(() {
      _testing = true;
      _test = next;
    });
    _publish();
  }

  void _endTest() {
    setState(() => _testing = false);
    _publish();
  }

  @override
  Widget build(BuildContext context) {
    final show = context.isSpooky && kDebugMode && widget.showTestPanel;
    if (!show) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        PositionedDirectional(
          end: DwinoSpacing.md,
          bottom: DwinoSpacing.md,
          child: _TestPanel(
            state: _effective,
            testing: _testing,
            onChanged: _setTest,
            onEnd: _endTest,
            onReplay: () => HauntingBus.replay.value++,
          ),
        ),
      ],
    );
  }
}

/// Draws the haunting published on [HauntingBus] over everything under it, and shakes it for a possessed reveal. Put it
/// once around the page area of the app scaffold, so the navigation stays clear. Idle, in the standard style and with nothing published it costs nothing: no painter
/// and no running animation.
class HauntingLayer extends StatefulWidget {
  final Widget child;
  const HauntingLayer({super.key, required this.child});

  @override
  State<HauntingLayer> createState() => _HauntingLayerState();
}

class _HauntingLayerState extends State<HauntingLayer> with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_loopSeconds * 1000).round()),
  );
  late final AnimationController _intro = AnimationController(vsync: this, duration: _revealDuration, value: 1);

  HauntingState _s = HauntingBus.state.value;

  bool get _still => spookyStill(context);

  @override
  void initState() {
    super.initState();
    HauntingBus.state.addListener(_onState);
    HauntingBus.replay.addListener(_onReplay);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void dispose() {
    HauntingBus.state.removeListener(_onState);
    HauntingBus.replay.removeListener(_onReplay);
    _loop.dispose();
    _intro.dispose();
    super.dispose();
  }

  void _onState() {
    final before = _s;
    final after = HauntingBus.state.value;
    if (before == after) return;
    setState(() => _s = after);
    if (!after.finale) {
      _intro.value = 1;
    } else if (!before.finale) {
      _play();
    }
    _syncLoop();
  }

  void _onReplay() => _play();

  void _play() {
    if (_still || !context.isSpooky) {
      _intro.value = 1;
    } else {
      _intro.forward(from: 0);
    }
  }

  /// The ambient loop only runs while something is drawn.
  void _syncLoop() => spookySyncLoop(_loop, _still || !context.isSpooky || !_s.active);

  @override
  Widget build(BuildContext context) {
    final spooky = context.isSpooky;
    final s = _s;
    final still = _still;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        AnimatedBuilder(
          animation: _intro,
          child: widget.child,
          builder: (context, child) => Transform.translate(
            offset: spooky && !still && s.finale && s.tier == HauntingTier.possessed
                ? _shake(_intro.value)
                : Offset.zero,
            child: child,
          ),
        ),
        if (spooky && s.active)
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: s.dread),
                    duration: const Duration(milliseconds: 450),
                    builder: (context, dread, _) => CustomPaint(
                      painter: _HauntingPainter(
                        repaint: Listenable.merge([_loop, _intro]),
                        loop: _loop,
                        intro: _intro,
                        dread: dread,
                        presence: 1,
                        finale: s.finale ? s.tier : null,
                        still: still,
                        colors: context.colors,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// A short rumble in the first 0.7 seconds of a possessed reveal.
  static Offset _shake(double reveal) {
    const part = 0.27;
    if (reveal >= part) return Offset.zero;
    final k = 1 - reveal / part;
    return Offset(math.sin(reveal * 520) * 6 * k, math.cos(reveal * 430) * 3 * k);
  }
}

double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double _easeOut(double x) => 1 - (1 - x) * (1 - x) * (1 - x);

double _gauss(double x, double centre, double width) {
  final k = (x - centre) / width;
  return math.exp(-k * k);
}

class _HauntingPainter extends CustomPainter {
  final Animation<double> loop;
  final Animation<double> intro;
  final double dread;
  final double presence;
  final HauntingTier? finale;
  final bool still;
  final DwinoColors colors;

  _HauntingPainter({
    required Listenable repaint,
    required this.loop,
    required this.intro,
    required this.dread,
    required this.presence,
    required this.finale,
    required this.still,
    required this.colors,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (presence < 0.01 || size.isEmpty) return;
    final v = loop.value;
    final dark = presence * _smooth(0.12, 0.9, dread);
    final light = presence * (1 - _smooth(0.0, 0.4, dread));
    if (light > 0.01) _light(canvas, size, v, light);
    if (dark > 0.01) {
      _vignette(canvas, size, v, dark);
      _blood(canvas, size, v, presence * _smooth(0.55, 1, dread));
      _webs(canvas, size);
      _eyes(canvas, size, v);
      _cracks(canvas, size, presence * _smooth(0.7, 1, dread));
      if (!still) _lightning(canvas, size, v, presence * _smooth(0.8, 1, dread));
    }
    final tier = finale;
    if (tier != null && intro.value < 1) _reveal(canvas, size, tier, intro.value);
  }

  // Warm light from above and fireflies that rise and fade.
  void _light(Canvas canvas, Size size, double v, double light) {
    final c = colors;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.15),
          radius: 1.3,
          colors: [
            c.warning.withValues(alpha: 0.2 * light),
            c.warning.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    for (var i = 0; i < 18; i++) {
      final cycles = 2 + i % 3;
      final rise = (v * cycles + spookyNoise(i)) % 1;
      final x = size.width * (spookyNoise(i * 2 + 1) + 0.03 * math.sin(_tau * (v * cycles * 3 + i)));
      final y = size.height * (1 - rise);
      final a = math.sin(math.pi * rise) * light;
      final r = 1.4 + (i % 3) * 0.7;
      canvas.drawCircle(Offset(x, y), r * 3.4, Paint()..color = c.warning.withValues(alpha: 0.1 * a));
      canvas.drawCircle(Offset(x, y), r, Paint()..color = c.warning.withValues(alpha: 0.8 * a));
    }
  }

  // Shadow that closes in from the edges, with a candle-like flicker once it is heavy.
  void _vignette(Canvas canvas, Size size, double v, double dark) {
    final rect = Offset.zero & size;
    final shade = colors.surfaceSunken;
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    final flicker = dread > 0.4 && !still ? 0.88 + 0.12 * spookyFlicker(v, loopSeconds: _loopSeconds) : 1.0;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: diag * 0.55 / size.shortestSide,
          colors: [
            shade.withValues(alpha: 0),
            shade.withValues(alpha: 0.62 * dark * flicker),
          ],
          stops: const [0.5, 1],
        ).createShader(rect),
    );
  }

  // Red edges that pulse like a heartbeat.
  void _blood(Canvas canvas, Size size, double v, double amount) {
    if (amount < 0.01) return;
    final rect = Offset.zero & size;
    final x = (v * 40) % 1;
    final beat = still ? 0.5 : (_gauss(x, 0.12, 0.05) + 0.7 * _gauss(x, 0.32, 0.06)).clamp(0.0, 1.0);
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: diag * 0.55 / size.shortestSide,
          colors: [
            colors.danger.withValues(alpha: 0),
            colors.danger.withValues(alpha: 0.4 * amount * (0.4 + 0.6 * beat)),
          ],
          stops: const [0.55, 1],
        ).createShader(rect),
    );
  }

  // Cobwebs that grow out of the corners one after another.
  void _webs(Canvas canvas, Size size) {
    final base = math.min(size.shortestSide * 0.45, 210.0);
    final corners = [
      (Offset.zero, 1.0, 1.0, 0.3),
      (Offset(size.width, 0), -1.0, 1.0, 0.3),
      (Offset(0, size.height), 1.0, -1.0, 0.55),
      (Offset(size.width, size.height), -1.0, -1.0, 0.75),
    ];
    for (final (corner, sx, sy, from) in corners) {
      final grow = _smooth(from, from + 0.25, dread) * presence;
      if (grow < 0.02) continue;
      _web(canvas, corner, sx, sy, base * (0.5 + 0.5 * grow), grow);
    }
  }

  void _web(Canvas canvas, Offset corner, double sx, double sy, double len, double grow) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = colors.textSecondary.withValues(alpha: 0.5 * grow);
    const spokes = 5;
    Offset at(int k, double radius) {
      final a = k / (spokes - 1) * math.pi / 2;
      return corner + Offset(sx * math.cos(a) * radius, sy * math.sin(a) * radius);
    }

    for (var k = 0; k < spokes; k++) {
      canvas.drawLine(corner, at(k, len), paint);
    }
    for (var ring = 1; ring <= 4; ring++) {
      final radius = len * ring / 4;
      final path = Path()..moveTo(at(0, radius).dx, at(0, radius).dy);
      for (var k = 1; k < spokes; k++) {
        final from = at(k - 1, radius);
        final to = at(k, radius);
        // Each thread sags towards the corner.
        final mid = Offset.lerp(Offset.lerp(from, to, 0.5)!, corner, 0.16)!;
        path.quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  // Pairs of eyes at the edges. One more opens for every tenth of dread; they blink now and then.
  void _eyes(Canvas canvas, Size size, double v) {
    final eyeColor = dread > 0.65 ? colors.danger : colors.warning;
    for (var i = 0; i < 10; i++) {
      final f = (dread * 11 - i).clamp(0.0, 1.0) * presence;
      if (f < 0.02) continue;
      final along = 0.12 + 0.76 * spookyNoise(i * 3 + 1);
      final inset = 0.02 + 0.05 * spookyNoise(i * 7 + 2);
      final at = switch (i % 4) {
        0 => Offset(size.width * inset, size.height * along),
        1 => Offset(size.width * (1 - inset), size.height * along),
        2 => Offset(size.width * along, size.height * inset),
        _ => Offset(size.width * along, size.height * (1 - inset)),
      };
      final s = 5 + 4 * spookyNoise(i * 5 + 3);
      final blink = (v * (2 + i % 3) + spookyNoise(i)) % 1;
      final open = still || blink > 0.04 ? 1.0 : ((blink / 0.04 - 0.5).abs() * 2).clamp(0.08, 1.0);
      for (final dx in [-s * 1.3, s * 1.3]) {
        final centre = at + Offset(dx, 0);
        canvas.drawCircle(centre, s * 3, Paint()..color = eyeColor.withValues(alpha: 0.16 * f));
        final eye = Rect.fromCenter(center: centre, width: s * 1.8, height: s * 0.8 * open);
        canvas.drawOval(eye, Paint()..color = eyeColor.withValues(alpha: 0.9 * f));
        // A slit pupil.
        canvas.drawRect(
          Rect.fromCenter(center: centre, width: s * 0.2, height: s * 0.8 * open),
          Paint()..color = colors.surfaceSunken.withValues(alpha: f),
        );
      }
    }
  }

  // Cracks that spread across the screen from the edges.
  void _cracks(Canvas canvas, Size size, double amount) {
    if (amount < 0.02) return;
    final starts = [Offset(0, size.height * 0.3), Offset(size.width, size.height * 0.65), Offset(size.width * 0.6, 0)];
    final centre = size.center(Offset.zero);
    final step = size.shortestSide * 0.07;
    const segments = 8;
    final shown = segments * amount;
    for (var j = 0; j < starts.length; j++) {
      final path = Path()..moveTo(starts[j].dx, starts[j].dy);
      var at = starts[j];
      for (var k = 0; k < shown.ceil(); k++) {
        final toCentre = math.atan2(centre.dy - at.dy, centre.dx - at.dx);
        final angle = toCentre + (spookyNoise(j * 11 + k) - 0.5) * 1.3;
        final length = step * (k + 1 > shown ? shown - k : 1.0);
        at += Offset(math.cos(angle), math.sin(angle)) * length;
        path.lineTo(at.dx, at.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeJoin = StrokeJoin.bevel
          ..color = colors.surfaceSunken.withValues(alpha: 0.6),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.bevel
          ..color = colors.textPrimary.withValues(alpha: 0.55 * amount),
      );
    }
  }

  // Two soft flashes per loop, a dozen seconds apart. They fade in and out over about a quarter of a second.
  void _lightning(Canvas canvas, Size size, double v, double amount) {
    if (amount < 0.02) return;
    final flash = math.max(_gauss(v, 0.31, 0.006), _gauss(v, 0.77, 0.008));
    if (flash < 0.01) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.textPrimary.withValues(alpha: 0.14 * flash * amount));
  }

  // The one-time reveal of the results, in the style of the mood.
  void _reveal(Canvas canvas, Size size, HauntingTier tier, double i) {
    final c = colors;
    final rect = Offset.zero & size;
    final centre = size.center(Offset.zero);
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    switch (tier) {
      case HauntingTier.serene:
        canvas.drawRect(rect, Paint()..color = c.warning.withValues(alpha: 0.22 * (1 - i) * (1 - i)));
        for (final delay in [0.0, 0.18]) {
          final k = ((i - delay) / (1 - delay)).clamp(0.0, 1.0);
          if (k <= 0) continue;
          canvas.drawCircle(
            centre,
            diag * 0.6 * _easeOut(k),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 + 10 * (1 - k)
              ..color = c.warning.withValues(alpha: 0.55 * (1 - k)),
          );
        }
        for (var n = 0; n < 28; n++) {
          final angle = _tau * spookyNoise(n + 40);
          final dist = diag * 0.5 * _easeOut(i) * (0.35 + 0.65 * spookyNoise(n + 90));
          final p = centre + Offset(math.cos(angle), math.sin(angle) * 0.8 - 0.25 * i) * dist;
          final r = 3 + 4 * spookyNoise(n + 130);
          final sparkle = Paint()
            ..strokeWidth = 1.4
            ..color = c.warning.withValues(alpha: (1 - i) * 0.9);
          canvas.drawLine(p - Offset(r, 0), p + Offset(r, 0), sparkle);
          canvas.drawLine(p - Offset(0, r), p + Offset(0, r), sparkle);
        }
      case HauntingTier.uneasy:
        // A band of cold fog sweeps across.
        final band = size.width * 0.7;
        final x = -band / 2 + (size.width + band) * i;
        final area = Rect.fromLTWH(x - band / 2, 0, band, size.height);
        canvas.drawRect(
          area,
          Paint()
            ..shader = LinearGradient(
              colors: [
                c.info.withValues(alpha: 0),
                c.info.withValues(alpha: 0.24 * math.sin(math.pi * i)),
                c.info.withValues(alpha: 0),
              ],
            ).createShader(area),
        );
      case HauntingTier.haunted:
        // The lights gutter about twice a second and die away.
        final k = 1 - i;
        canvas.drawRect(
          rect,
          Paint()..color = c.surfaceSunken.withValues(alpha: 0.6 * k * (0.5 + 0.5 * math.sin(i * 26))),
        );
      case HauntingTier.possessed:
        canvas.drawRect(rect, Paint()..color = c.danger.withValues(alpha: 0.4 * math.exp(-i * 7)));
        canvas.drawCircle(
          centre,
          diag * 0.7 * _easeOut(i),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 + 8 * (1 - i)
            ..color = c.danger.withValues(alpha: 0.6 * (1 - i)),
        );
    }
  }

  @override
  bool shouldRepaint(_HauntingPainter old) =>
      old.dread != dread ||
      old.presence != presence ||
      old.finale != finale ||
      old.still != still ||
      old.colors != colors;
}

/// A bar that shows the current dread of the spooky style, with the name of its mood.
class HauntingMeter extends StatelessWidget {
  final double dread;
  const HauntingMeter({super.key, required this.dread});

  @override
  Widget build(BuildContext context) {
    if (!context.isSpooky) return const SizedBox.shrink();
    final t = context.tr.companion.haunting;
    final c = context.colors;
    final tier = hauntingTier(dread);
    final name = hauntingTierName(context, tier);
    final fill = Color.lerp(c.success, c.danger, _smooth(0.1, 0.8, dread))!;
    return Semantics(
      label: '${t.meterLabel}: $name',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Text(t.meterLabel, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(width: DwinoSpacing.md),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: dread),
                duration: const Duration(milliseconds: 450),
                builder: (context, value, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(DwinoSpacing.xs),
                  child: SizedBox(
                    height: DwinoSpacing.sm,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: c.surfaceSunken),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: value.clamp(0.03, 1.0),
                          child: ColoredBox(color: Color.lerp(c.success, c.danger, _smooth(0.1, 0.8, value))!),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: DwinoSpacing.md),
            Text(name, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: fill)),
          ],
        ),
      ),
    );
  }
}

/// What the mood is called. Shared by the meter and the verdict.
String hauntingTierName(BuildContext context, HauntingTier tier) {
  final n = context.tr.companion.haunting.tierName;
  return switch (tier) {
    HauntingTier.serene => n.serene,
    HauntingTier.uneasy => n.uneasy,
    HauntingTier.haunted => n.haunted,
    HauntingTier.possessed => n.possessed,
  };
}

/// The verdict on the results screen: a title in the gothic face and a line in the plain face. Nothing in the
/// standard style.
class HauntingVerdict extends StatelessWidget {
  final HauntingTier tier;
  const HauntingVerdict({super.key, required this.tier});

  @override
  Widget build(BuildContext context) {
    if (!context.isSpooky) return const SizedBox.shrink();
    final v = context.tr.companion.haunting.verdict;
    final (title, body) = switch (tier) {
      HauntingTier.serene => (v.serene.title, v.serene.body),
      HauntingTier.uneasy => (v.uneasy.title, v.uneasy.body),
      HauntingTier.haunted => (v.haunted.title, v.haunted.body),
      HauntingTier.possessed => (v.possessed.title, v.possessed.body),
    };
    return Semantics(
      liveRegion: true,
      child: SectionCard(
        spookyIndex: tier.index + 4,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpookyHeading(title),
            const SizedBox(height: DwinoSpacing.sm),
            Text(body),
          ],
        ),
      ),
    );
  }
}

// ---- TEMPORARY test panel ----------------------------------------------------------------------------------------
// Lets a developer drive the haunting by hand, without playing a game or taking a quiz. Debug builds and the spooky
// style only. Delete this class and the `_TestPanel` entry in `HauntingStage.build` when the effect is approved. Its
// text is not translated for that reason.

class _TestPanel extends StatefulWidget {
  final HauntingState state;
  final bool testing;
  final ValueChanged<HauntingState> onChanged;
  final VoidCallback onEnd;
  final VoidCallback onReplay;

  const _TestPanel({
    required this.state,
    required this.testing,
    required this.onChanged,
    required this.onEnd,
    required this.onReplay,
  });

  @override
  State<_TestPanel> createState() => _TestPanelState();
}

class _TestPanelState extends State<_TestPanel> {
  bool _open = false;

  HauntingState get _s => widget.state.copyWith(active: true);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    if (!_open) {
      return ActionChip(
        avatar: const Icon(Icons.bug_report_outlined, size: 18),
        label: const Text('Haunting test'),
        onPressed: () => setState(() => _open = true),
      );
    }
    final s = _s;
    return Material(
      color: c.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DwinoSpacing.sm),
        side: BorderSide(color: c.outline),
      ),
      child: SizedBox(
        width: 350,
        child: Padding(
          padding: const EdgeInsets.all(DwinoSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Haunting test (temporary)', style: theme.textTheme.labelLarge)),
                  IconButton(
                    tooltip: 'Close and use the real state',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      widget.onEnd();
                      setState(() => _open = false);
                    },
                  ),
                ],
              ),
              Text(
                '${widget.testing ? 'Test' : 'Real'}: ${s.tier.name}, dread ${s.dread.toStringAsFixed(2)}',
                style: theme.textTheme.bodySmall,
              ),
              Slider(
                value: s.dread,
                onChanged: (v) => widget.onChanged(s.copyWith(dread: v)),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onChanged(s.copyWith(dread: hauntingStep(s.dread, good: true))),
                      child: const Text('Right'),
                    ),
                  ),
                  const SizedBox(width: DwinoSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onChanged(s.copyWith(dread: hauntingStep(s.dread, good: false))),
                      child: const Text('Wrong'),
                    ),
                  ),
                  const SizedBox(width: DwinoSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onChanged(HauntingState(dread: kHauntingStart, finale: s.finale)),
                      child: const Text('Reset'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Results effect'),
                value: s.finale,
                onChanged: (v) => widget.onChanged(s.copyWith(finale: v)),
              ),
              if (s.finale) OutlinedButton(onPressed: widget.onReplay, child: const Text('Replay reveal')),
            ],
          ),
        ),
      ),
    );
  }
}
