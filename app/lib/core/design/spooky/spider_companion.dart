import 'dart:async';
import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/spider_motion.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/gestures.dart' show PointerDownEvent, kSecondaryMouseButton;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

const double _fadeInSeconds = 0.4;

/// How long the spider rests between two wander legs, and how long it stays next to a right click before it wanders on.
const double _restMinSeconds = 1;
const double _restMaxSeconds = 4;
const Duration _clickStay = Duration(seconds: 4);

/// A small drawn spider that wanders around over [child] on its own. When the user right-clicks (the secondary mouse
/// button), it runs to a spot next to that point (never on top of it) and stays there for a few seconds before it
/// wanders on. Other clicks and taps do not move it. It is a layer above the content: it ignores pointer input, is not
/// in the semantics tree and only listens to the pointer events that reach it from the content, without taking them.
///
/// The ticker runs only while the spider moves or fades; while it rests, a timer wakes it for the next leg. Nothing
/// ticks while the app is in the background. With [enabled] false nothing is shown and nothing ticks.
class SpiderCompanionLayer extends StatefulWidget {
  final bool enabled;
  final Widget child;
  const SpiderCompanionLayer({super.key, required this.enabled, required this.child});

  @override
  State<SpiderCompanionLayer> createState() => _SpiderCompanionLayerState();
}

/// What the painter draws; it repaints when this notifies, so the widget tree is not rebuilt per frame.
class _SpiderScene extends ChangeNotifier {
  SpiderPose pose = const SpiderPose(position: Offset.zero);
  double opacity = 0;

  void changed() => notifyListeners();
}

class _SpiderCompanionLayerState extends State<SpiderCompanionLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _scene = _SpiderScene();
  final _random = math.Random();
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;

  /// The point the spider is walking to on a wander leg.
  Offset _waypoint = Offset.zero;

  /// The last right click while the spider heads for it or stays next to it; null while it wanders.
  Offset? _click;

  Timer? _rest;
  bool _visible = false;
  bool _background = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The size is only known after the first layout.
    if (widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _begin();
      });
    }
  }

  @override
  void didUpdateWidget(SpiderCompanionLayer old) {
    super.didUpdateWidget(old);
    if (widget.enabled == old.enabled) return;
    widget.enabled ? _begin() : _reset();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    if (background == _background) return;
    _background = background;
    background ? _reset() : _begin();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rest?.cancel();
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  bool get _active => widget.enabled && !_background;

  /// The size of the layer, or empty before the first layout.
  Size get _size {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size : Size.zero;
  }

  /// Hides the spider at once and stops the ticker and the timer.
  void _reset() {
    _rest?.cancel();
    _visible = false;
    _click = null;
    _ticker.stop();
    _last = null;
    if (_scene.opacity != 0) {
      _scene.opacity = 0;
      _scene.changed();
    }
  }

  /// Shows the spider at a random place and sets it wandering. Waits for the first layout when the size is not known.
  void _begin() {
    if (!_active) return;
    final size = _size;
    if (size.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _begin();
      });
      return;
    }
    _reset();
    _visible = true;
    final start = Offset(
      spiderEdgeMargin + _random.nextDouble() * math.max(0, size.width - 2 * spiderEdgeMargin),
      spiderEdgeMargin + _random.nextDouble() * math.max(0, size.height - 2 * spiderEdgeMargin),
    );
    _scene.pose = SpiderPose(position: start, heading: (_random.nextDouble() - 0.5) * 2 * math.pi);
    _wander();
  }

  /// Picks the next wander leg and starts walking it.
  void _wander() {
    _rest?.cancel();
    if (!_active || !_visible) return;
    final size = _size;
    _click = null;
    _waypoint = spiderWanderTarget(_scene.pose.position, size.width, size.height, _random);
    _wake();
  }

  /// Waits, then calls [then]; the ticker is stopped meanwhile.
  void _restFor(Duration d, VoidCallback then) {
    _rest?.cancel();
    _rest = Timer(d, () {
      if (mounted) then();
    });
  }

  void _wake() {
    if (_ticker.isActive || !_active) return;
    _last = null;
    _ticker.start();
  }

  Offset _target() {
    final click = _click;
    return click == null ? _waypoint : spiderTarget(click, _scene.pose);
  }

  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    final dt = last == null ? 0.0 : (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond;
    final target = _target();
    // A long frame (for example after a pause) is not a long step: the spring only integrates short steps.
    final pose = spiderStepTo(_scene.pose, target, dt, maxSpeed: _click == null ? spiderWanderSpeed : spiderMaxSpeed);
    _scene.pose = pose;
    final settled = spiderSettledAt(_target(), pose);

    final goal = _visible ? 1.0 : 0.0;
    if (_scene.opacity < goal) {
      _scene.opacity = math.min(goal, _scene.opacity + dt / _fadeInSeconds);
    }
    _scene.changed();

    if (settled && _scene.opacity == goal) {
      _ticker.stop();
      _last = null;
      if (_click != null) {
        _restFor(_clickStay, _wander);
      } else {
        final seconds = _restMinSeconds + _random.nextDouble() * (_restMaxSeconds - _restMinSeconds);
        _restFor(Duration(milliseconds: (seconds * 1000).round()), _wander);
      }
    }
  }

  /// A right click anywhere: the spider runs to the spot next to it.
  void _onPointerDown(PointerDownEvent e) {
    if (!_active || !_visible || e.buttons & kSecondaryMouseButton == 0) return;
    _rest?.cancel();
    _click = e.localPosition;
    _wake();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SpiderPainter(_scene, body: c.textPrimary, leg: c.textSecondary, eye: c.brand),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpiderPainter extends CustomPainter {
  final _SpiderScene scene;
  final Color body;
  final Color leg;
  final Color eye;

  _SpiderPainter(this.scene, {required this.body, required this.leg, required this.eye}) : super(repaint: scene);

  @override
  void paint(Canvas canvas, Size size) {
    final a = scene.opacity;
    if (a <= 0) return;
    final pose = scene.pose;
    canvas.save();
    canvas.translate(pose.position.dx, pose.position.dy);
    canvas.rotate(pose.heading);
    canvas.scale(spiderSize);

    final legPaint = Paint()
      ..color = leg.withValues(alpha: a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Four legs on each side; neighbours swing in opposite directions, like a real walking spider.
    for (var i = 0; i < 4; i++) {
      final swing = math.sin(pose.legPhase + (i.isEven ? 0 : math.pi)) * 0.35;
      final spread = (-0.55 + i * 0.37) + swing;
      for (final side in const [-1.0, 1.0]) {
        final base = Offset(2.5 - i * 2.2, side * 2.5);
        final knee = base + Offset(math.sin(spread) * 8, side * (6 + math.cos(spread) * 3) - 2);
        final foot = knee + Offset(math.sin(spread) * 5 - 1.5, side * 7);
        canvas.drawPath(
          Path()
            ..moveTo(base.dx, base.dy)
            ..lineTo(knee.dx, knee.dy)
            ..lineTo(foot.dx, foot.dy),
          legPaint,
        );
      }
    }

    final bodyPaint = Paint()..color = body.withValues(alpha: a);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-5, 0), width: 11, height: 8.5), bodyPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(2, 0), width: 7, height: 6), bodyPaint);
    final eyePaint = Paint()..color = eye.withValues(alpha: a);
    canvas.drawCircle(const Offset(4.6, -1.2), 0.9, eyePaint);
    canvas.drawCircle(const Offset(4.6, 1.2), 0.9, eyePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpiderPainter old) => old.body != body || old.leg != leg || old.eye != eye;
}
