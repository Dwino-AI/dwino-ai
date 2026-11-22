// Animated camera framing for Tutor replies (Requirement 24.2, 24.9, 39). Manual pan or zoom stops automatic
// tracking until the next reply.
import 'dart:async';
import 'dart:math' as math;

import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/viewport.dart';
import 'package:flutter/animation.dart';

/// Where the camera should be to show a rectangle.
typedef CameraTarget = ({double zoom, Pt center});

class CameraDirector {
  static const double padding = 0.10;
  static const Duration minDuration = Duration(milliseconds: 300);
  static const Duration maxDuration = Duration(milliseconds: 500);

  final ViewportController viewport;
  final bool Function() reducedMotion;
  late final AnimationController _controller;
  StreamSubscription<void>? _userSub;
  Completer<void>? _running;
  bool _autoTracking = true;

  CameraDirector({required this.viewport, required TickerProvider vsync, bool Function()? reducedMotion})
    : reducedMotion = reducedMotion ?? (() => false) {
    _controller = AnimationController(vsync: vsync);
    _userSub = viewport.userAdjustments.listen((_) => userTookControl());
  }

  /// False after the Student pans or zooms, until [beginReply].
  bool get autoTracking => _autoTracking;

  /// The camera that shows [rect] with 10% padding on each side, clamped to the board and the zoom range.
  static CameraTarget targetFor(BRect rect, Size view) {
    final fit = BoardTransform.fitScale(view);
    final clamped = BoardGeometry.clampRect(rect) ?? BoardGeometry.bounds;
    final w = math.max(clamped.width * (1 + 2 * padding), 1.0);
    final h = math.max(clamped.height * (1 + 2 * padding), 1.0);
    final zoom = fit <= 0
        ? ViewportController.minZoom
        : math.min(view.width / w, view.height / h) / fit;
    return (
      zoom: zoom.clamp(ViewportController.minZoom, ViewportController.maxZoom).toDouble(),
      center: clamped.center,
    );
  }

  /// A new reply starts: automatic framing is allowed again.
  void beginReply() => _autoTracking = true;

  /// The Student took the camera. Stops any running movement and automatic tracking for this reply.
  void userTookControl() {
    _autoTracking = false;
    cancel();
  }

  /// Frames [rect]. Completes when the movement ends or is cancelled. Does nothing while the Student has control.
  Future<void> frame(BRect rect) {
    if (!_autoTracking || viewport.viewSize.isEmpty) return Future.value();
    cancel();
    final target = targetFor(rect, viewport.viewSize);
    final fromZoom = viewport.zoom;
    final fromCenter = viewport.center;
    if (reducedMotion()) {
      viewport.set(zoom: target.zoom, center: target.center);
      return Future.value();
    }
    final distance = math.sqrt(
      math.pow(target.center.x - fromCenter.x, 2) + math.pow(target.center.y - fromCenter.y, 2),
    );
    final travel = math.min(1.0, distance / BoardSpec.width + (target.zoom - fromZoom).abs() / ViewportController.maxZoom);
    _controller.duration = Duration(
      milliseconds: (minDuration.inMilliseconds + (maxDuration - minDuration).inMilliseconds * travel).round(),
    );
    final curve = CurveTween(curve: Curves.easeInOut);
    final done = Completer<void>();
    _running = done;
    void tick() {
      if (!_autoTracking) return;
      final t = curve.transform(_controller.value);
      viewport.set(
        zoom: fromZoom + (target.zoom - fromZoom) * t,
        center: Pt(
          fromCenter.x + (target.center.x - fromCenter.x) * t,
          fromCenter.y + (target.center.y - fromCenter.y) * t,
        ),
      );
    }

    _controller
      ..removeListener(tick)
      ..addListener(tick);
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      _controller.removeListener(tick);
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  /// Stops a running movement where it is (for example when playback halts).
  void cancel() {
    _controller.stop();
    final running = _running;
    _running = null;
    if (running != null && !running.isCompleted) running.complete();
  }

  void dispose() {
    _userSub?.cancel();
    _controller.dispose();
  }
}
