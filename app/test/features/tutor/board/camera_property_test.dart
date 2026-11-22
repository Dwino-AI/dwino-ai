import 'dart:ui';

import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/viewport.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// Advances animation tickers by hand, so a property can run thousands of steps without a widget tree.
class _Clock implements TickerProvider {
  Duration now = Duration.zero;
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);

  void advance(Duration d) {
    now += d;
    binding.handleBeginFrame(now);
    binding.handleDrawFrame();
  }
}

void main() {
  const view = Size(800, 600);
  final step = combine4(
    integer(min: 0, max: 3),
    float(min: 0, max: 1500, nan: false, infinity: false),
    float(min: 0, max: 1100, nan: false, infinity: false),
    integer(min: 1, max: 700),
  );

  // Feature: dwino-ai-platform, Property 18: Camera tracking pauses after manual control
  property(
    'Feature: dwino-ai-platform, Property 18: no automatic movement after a manual pan or zoom until the next reply',
    () {
      forAll(list(step, minLength: 1, maxLength: 40), (steps) {
        final clock = _Clock();
        final viewport = ViewportController()..viewSize = view;
        final director = CameraDirector(viewport: viewport, vsync: clock);
        addTearDown(() {
          director.dispose();
          viewport.dispose();
        });

        var changes = 0;
        viewport.addListener(() => changes++);
        ({double zoom, Pt center})? frozen; // the camera when the Student took control

        for (final (kind, a, b, ms) in steps) {
          switch (kind) {
            case 0: // the Tutor frames something
              director.frame(BRect.fromXYWH(a, b, 100 + a % 300, 80 + b % 200));
            case 1: // the Student pans or zooms
              if (ms.isEven) {
                viewport.panBy(Offset(a - 700, b - 500), view);
              } else {
                viewport.zoomBy(0.5 + a / 800, Offset(a % 800, b % 600), view);
              }
              frozen = (zoom: viewport.zoom, center: viewport.center);
            case 2: // a new reply
              director.beginReply();
              frozen = null;
            default:
              break;
          }
          final before = changes;
          clock.advance(Duration(milliseconds: ms));
          if (frozen != null) {
            expect(director.autoTracking, isFalse);
            expect(changes, before, reason: 'the camera moved by itself after a manual change');
            expect(viewport.zoom, frozen.zoom);
            expect(viewport.center, frozen.center);
          }
        }
        // Automatic framing is available again in the next reply.
        director.beginReply();
        expect(director.autoTracking, isTrue);
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 18: framing in a new reply moves the camera again', () {
    forAll(
      combine2(
        float(min: 0, max: 1200, nan: false, infinity: false),
        float(min: 0, max: 900, nan: false, infinity: false),
      ),
      (v) {
        final clock = _Clock();
        final viewport = ViewportController()..viewSize = view;
        final director = CameraDirector(viewport: viewport, vsync: clock, reducedMotion: () => true);
        addTearDown(() {
          director.dispose();
          viewport.dispose();
        });
        viewport.panBy(const Offset(5, 5), view);
        director.frame(BRect.fromXYWH(v.$1, v.$2, 100, 80)); // ignored
        expect(viewport.zoom, 1);
        director.beginReply();
        director.frame(BRect.fromXYWH(v.$1, v.$2, 100, 80));
        expect(viewport.zoom, greaterThan(1));
      },
    );
  });

  test('the manual clock really drives the animation (guards the properties above)', () {
    final clock = _Clock();
    final viewport = ViewportController()..viewSize = view;
    final director = CameraDirector(viewport: viewport, vsync: clock);
    addTearDown(() {
      director.dispose();
      viewport.dispose();
    });
    director.frame(BRect.fromXYWH(400, 300, 100, 80));
    clock.advance(const Duration(milliseconds: 16));
    clock.advance(const Duration(milliseconds: 250));
    expect(viewport.zoom, greaterThan(1));
  });
}
