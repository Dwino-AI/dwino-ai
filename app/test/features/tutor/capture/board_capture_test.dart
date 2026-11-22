import 'dart:typed_data';
import 'dart:ui';

import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/frame_sampler.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _paper = Color(0xFFFFFFFF);
const _ink = Color(0xFF000000);
const _palette = BoardInkPalette(
  ink: _ink,
  blue: Color(0xFF0000FF),
  red: Color(0xFFFF0000),
  green: Color(0xFF00FF00),
  orange: Color(0xFFFF8800),
);

(int, int, int) _pixel(Uint8List rgba, int x, int y) {
  final i = (y * BoardCapture.width + x) * 4;
  return (rgba[i], rgba[i + 1], rgba[i + 2]);
}

void main() {
  testWidgets('renders paper, strokes and Tutor elements at 720x540', (tester) async {
    await tester.runAsync(() async {
      var state = const BoardState.empty();
      // A thick horizontal line across the middle of the board (y = 600 -> 270 px).
      state = state.apply(
        const AddStroke(
          InkStroke(id: 'a', origin: Origin.student, points: [Pt(200, 600), Pt(1400, 600)], argb: 0, width: 20),
        ),
      );
      state = state.apply(
        AddElement(
          PlotElement(
            id: 'p',
            origin: Origin.tutor,
            rect: BRect.fromXYWH(200, 800, 600, 300),
            expression: 'x',
            xMin: -1,
            xMax: 1,
            yMin: -1,
            yMax: 1,
            argb: 0,
          ),
        ),
      );
      final capture = BoardCapture(source: () => state, paper: _paper, palette: _palette);
      final frame = await capture.frame();
      expect(frame.rgba.length, BoardCapture.frameBytes);
      expect(frame.reused, isFalse);
      expect(_pixel(frame.rgba, 10, 10), (255, 255, 255)); // paper
      expect(_pixel(frame.rgba, 360, 270), (0, 0, 0)); // the stroke
      // The diagonal of the plot passes through the middle of its rectangle: (500, 950) -> (225, 427.5).
      expect(_pixel(frame.rgba, 225, 427), isNot((255, 255, 255)));
      capture.dispose();
    });
  });

  testWidgets('an unchanged revision reuses the previous pixels, a change renders again', (tester) async {
    await tester.runAsync(() async {
      var state = const BoardState.empty();
      final capture = BoardCapture(source: () => state, paper: _paper, palette: _palette);
      final first = await capture.frame();
      final second = await capture.frame();
      expect(second.reused, isTrue);
      expect(identical(second.rgba, first.rgba), isTrue);
      state = state.apply(
        const AddStroke(
          InkStroke(id: 'a', origin: Origin.student, points: [Pt(0, 0), Pt(100, 100)], argb: 0, width: 8),
        ),
      );
      final third = await capture.frame();
      expect(third.reused, isFalse);
      expect(third.revision, state.revision);
      capture.dispose();
    });
  });

  group('FrameSampler', () {
    CapturedFrame frame(int i) => CapturedFrame(Uint8List(4)..[0] = i, i, reused: false);

    test('delivers a frame at start, one per second, and a final one, in order', () {
      fakeAsync((async) {
        var n = 0;
        final got = <int>[];
        final sampler = FrameSampler(capture: () async => frame(n++), onFrame: (i, rgba) => got.add(i * 100 + rgba[0]));
        sampler.start();
        async.elapse(const Duration(milliseconds: 3500));
        expect(got, [0, 101, 202, 303]);
        sampler.finish();
        async.flushMicrotasks();
        expect(got.length, 5);
        expect(sampler.isRunning, isFalse);
        async.elapse(const Duration(seconds: 5));
        expect(got.length, 5);
      });
    });

    test('a slow capture delays the next frame instead of overlapping it', () {
      fakeAsync((async) {
        var active = 0, maxActive = 0;
        final got = <int>[];
        final sampler = FrameSampler(
          capture: () async {
            active++;
            if (active > maxActive) maxActive = active;
            await Future<void>.delayed(const Duration(milliseconds: 1500));
            active--;
            return frame(0);
          },
          onFrame: (i, _) => got.add(i),
        );
        sampler.start();
        async.elapse(const Duration(seconds: 6));
        sampler.cancel();
        async.flushMicrotasks();
        expect(maxActive, 1);
        expect(got, [...got]..sort());
      });
    });

    test('a failing capture is reported and later frames still arrive', () {
      fakeAsync((async) {
        var calls = 0;
        final errors = <Object>[];
        final got = <int>[];
        final sampler = FrameSampler(
          capture: () async => calls++ == 1 ? throw StateError('x') : frame(0),
          onFrame: (i, _) => got.add(i),
          onError: errors.add,
        );
        sampler.start();
        async.elapse(const Duration(milliseconds: 3100));
        expect(errors, hasLength(1));
        expect(got, [0, 2, 3]);
        sampler.cancel();
      });
    });
  });
}
