import 'dart:ui';

import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/viewport.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const view = Size(800, 600);

  test('target frames the rect with 10% padding on each side', () {
    final t = CameraDirector.targetFor(BRect.fromXYWH(400, 300, 400, 300), view);
    // padded 480 x 360 board units in an 800 x 600 view at fit scale 0.5: zoom = (800/480)/0.5
    expect(t.zoom, closeTo(800 / 480 / 0.5, 1e-9));
    expect(t.center, const Pt(600, 450));
  });

  test('target is clamped: huge rects give zoom 1, tiny rects give the maximum zoom', () {
    expect(CameraDirector.targetFor(BoardGeometry.bounds, view).zoom, 1);
    expect(CameraDirector.targetFor(BRect.fromXYWH(100, 100, 1, 1), view).zoom, ViewportController.maxZoom);
    final off = CameraDirector.targetFor(BRect.fromXYWH(5000, 5000, 100, 100), view);
    expect(BoardGeometry.bounds.contains(off.center), isTrue);
  });

  group('animation', () {
    late ViewportController viewport;
    late CameraDirector director;
    var reduced = false;

    setUp(() {
      reduced = false;
      viewport = ViewportController()..viewSize = view;
      director = CameraDirector(viewport: viewport, vsync: const TestVSync(), reducedMotion: () => reduced);
    });
    tearDown(() {
      director.dispose();
      viewport.dispose();
    });

    testWidgets('moves to the target within 300 to 500 ms', (tester) async {
      var done = false;
      director.frame(BRect.fromXYWH(400, 300, 200, 150)).then((_) => done = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(done, isFalse);
      expect(viewport.zoom, greaterThan(1));
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      expect(done, isTrue);
      final target = CameraDirector.targetFor(BRect.fromXYWH(400, 300, 200, 150), view);
      expect(viewport.zoom, closeTo(target.zoom, 1e-9));
    });

    testWidgets('reduced motion jumps immediately', (tester) async {
      reduced = true;
      await director.frame(BRect.fromXYWH(400, 300, 200, 150));
      expect(viewport.zoom, greaterThan(1));
    });

    testWidgets('a manual pan stops the running movement, and the next element is framed again', (tester) async {
      director.frame(BRect.fromXYWH(400, 300, 200, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      viewport.panBy(const Offset(10, 0), view);
      final zoomAtStop = viewport.zoom;
      await tester.pump(const Duration(milliseconds: 600));
      expect(viewport.zoom, zoomAtStop);

      reduced = true;
      await director.frame(BRect.fromXYWH(0, 0, 100, 100));
      expect(viewport.zoom, isNot(zoomAtStop));
    });

    testWidgets('framing is skipped while the board is held, and works again after release', (tester) async {
      reduced = true;
      viewport.holdByUser();
      await director.frame(BRect.fromXYWH(400, 300, 200, 150));
      expect(viewport.zoom, 1);
      viewport.releaseByUser();
      await director.frame(BRect.fromXYWH(400, 300, 200, 150));
      expect(viewport.zoom, greaterThan(1));
    });

    testWidgets('touching the board stops a running movement', (tester) async {
      director.frame(BRect.fromXYWH(400, 300, 200, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      viewport.holdByUser();
      final zoomAtHold = viewport.zoom;
      await tester.pump(const Duration(milliseconds: 600));
      expect(viewport.zoom, zoomAtHold);
      viewport.releaseByUser();
    });
  });
}
