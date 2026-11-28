import 'dart:async';
import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/spider_motion.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// How long a touch or stylus contact must stay down before the spider appears (Hold_Press).
const Duration spiderHoldDelay = Duration(milliseconds: 200);

const double _fadeInSeconds = 0.2;
const double _fadeOutSeconds = 0.4;

/// A small drawn spider that follows the pointer over [child]. It is a layer above the content: it ignores pointer
/// input, is not in the semantics tree and only listens to the pointer events that reach it from the content.
///
/// A mouse is followed while it is over the app. A touch or stylus contact shows the spider after a Hold_Press and
/// the spider follows it until it is released. The ticker runs only while the spider moves or fades, and not while the
/// app is in the background. With [enabled] false nothing is shown and nothing ticks.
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
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;

  Offset _pointer = Offset.zero;
  bool _wantVisible = false;

  /// After a mouse left the app the spider first walks to its last target, then fades.
  bool _arriveBeforeFade = false;
  bool _background = false;

  int? _touchId;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(SpiderCompanionLayer old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _reset();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    if (background == _background) return;
    _background = background;
    if (background) _reset();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hold?.cancel();
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  /// Hides the spider at once and stops the ticker.
  void _reset() {
    _hold?.cancel();
    _touchId = null;
    _wantVisible = false;
    _arriveBeforeFade = false;
    _ticker.stop();
    _last = null;
    if (_scene.opacity != 0) {
      _scene.opacity = 0;
      _scene.changed();
    }
  }

  bool get _active => widget.enabled && !_background;

  void _follow(Offset at) {
    if (!_active) return;
    _pointer = at;
    _arriveBeforeFade = false;
    if (!_wantVisible || _scene.opacity == 0) {
      // Appearing from nothing: start beside the pointer. A spider still fading out keeps walking from where it is.
      if (_scene.opacity == 0) _scene.pose = SpiderPose.nextTo(at);
      _wantVisible = true;
    }
    _wake();
  }

  void _leave({required bool arriveFirst}) {
    _wantVisible = false;
    _arriveBeforeFade = arriveFirst;
    if (_active) _wake();
  }

  void _wake() {
    if (_ticker.isActive || !_active) return;
    _last = null;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    final dt = last == null ? 0.0 : (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond;
    // A long frame (for example after a pause) is not a long step: the spring only integrates short steps.
    final pose = spiderStep(_scene.pose, _pointer, dt);
    _scene.pose = pose;
    final settled = spiderSettled(_pointer, pose);

    final show = _wantVisible || (_arriveBeforeFade && !settled);
    final goal = show ? 1.0 : 0.0;
    if (_scene.opacity < goal) {
      _scene.opacity = math.min(goal, _scene.opacity + dt / _fadeInSeconds);
    } else if (_scene.opacity > goal) {
      _scene.opacity = math.max(goal, _scene.opacity - dt / _fadeOutSeconds);
    }
    _scene.changed();

    if (settled && _scene.opacity == goal) {
      _ticker.stop();
      _last = null;
    }
  }

  void _onPointerDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse) return _follow(e.localPosition);
    if (_touchId != null) return;
    _touchId = e.pointer;
    _pointer = e.localPosition;
    _hold?.cancel();
    _hold = Timer(spiderHoldDelay, () {
      if (_touchId == e.pointer && mounted) _follow(_pointer);
    });
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (e.kind == PointerDeviceKind.mouse) return _follow(e.localPosition);
    if (e.pointer != _touchId) return;
    _pointer = e.localPosition;
    if (_wantVisible) _wake();
  }

  void _onTouchEnd(PointerEvent e) {
    if (e.kind == PointerDeviceKind.mouse || e.pointer != _touchId) return;
    _touchId = null;
    _hold?.cancel();
    _leave(arriveFirst: false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      onEnter: (e) => _follow(e.localPosition),
      onExit: (_) => _leave(arriveFirst: true),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: (e) {
          if (e.kind == PointerDeviceKind.mouse) _follow(e.localPosition);
        },
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onTouchEnd,
        onPointerCancel: _onTouchEnd,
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
