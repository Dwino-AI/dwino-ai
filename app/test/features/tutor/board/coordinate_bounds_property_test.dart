import 'dart:ui';

import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/viewport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // A coordinate: in range, out of range, or huge. Non-finite values are covered separately.
  final coord = float(min: -20000, max: 20000, nan: false, infinity: false);
  final size = float(min: 0, max: 30000, nan: false, infinity: false);

  bool inside(BRect r) => r.left >= 0 && r.top >= 0 && r.right <= BoardSpec.width && r.bottom <= BoardSpec.height;

  // Feature: dwino-ai-platform, Property 1: Board coordinates stay in bounds
  property(
    'Feature: dwino-ai-platform, Property 1: clamped rectangles lie inside the board, in-bounds ones are unchanged',
    () {
      forAll(combine4(coord, coord, size, size), (v) {
        final r = BRect.fromXYWH(v.$1, v.$2, v.$3, v.$4);
        final clamped = BoardGeometry.clampRect(r)!;
        expect(inside(clamped), isTrue, reason: '$r -> $clamped');
        if (inside(r)) expect(clamped, r);
        // Size is kept unless it exceeds the board.
        expect(clamped.width, closeTo(r.width.clamp(0, BoardSpec.width), 1e-6));
        expect(clamped.height, closeTo(r.height.clamp(0, BoardSpec.height), 1e-6));
      });
    },
  );

  property(
    'Feature: dwino-ai-platform, Property 1: clamped points lie inside the board, in-bounds ones are unchanged',
    () {
      forAll(combine2(coord, coord), (v) {
        final p = BoardGeometry.clampPoint(Pt(v.$1, v.$2))!;
        expect(BoardGeometry.bounds.contains(p), isTrue);
        if (BoardGeometry.bounds.contains(Pt(v.$1, v.$2))) expect(p, Pt(v.$1, v.$2));
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 1: non-finite coordinates are rejected', () {
    forAll(combine2(constantFrom([double.nan, double.infinity, double.negativeInfinity]), coord), (v) {
      expect(BoardGeometry.clampPoint(Pt(v.$1, v.$2)), isNull);
      expect(BoardGeometry.clampPoint(Pt(v.$2, v.$1)), isNull);
      expect(BoardGeometry.clampRect(BRect.fromXYWH(v.$1, v.$2, 10, 10)), isNull);
      expect(BoardGeometry.clampRect(BRect.fromXYWH(v.$2, v.$2, v.$1, 10)), isNull);
    });
  });

  property('Feature: dwino-ai-platform, Property 1: applied Tutor elements end up inside the board', () {
    forAll(combine4(coord, coord, size, size), (v) {
      final element = TextElement(
        id: 't',
        origin: Origin.tutor,
        rect: BRect.fromXYWH(v.$1, v.$2, v.$3, v.$4),
        text: 'x',
        size: 20,
        argb: 0,
      );
      final state = const BoardState.empty().apply(AddElement(element));
      final applied = state.elementById('t')!;
      expect(inside(applied.bounds), isTrue);
      expect(inside(state.registry['t']!.rect), isTrue);
      if (inside(element.rect)) expect(applied.bounds, element.rect);
    });
  });

  property('Feature: dwino-ai-platform, Property 1: camera targets show only board area', () {
    final viewSide = float(min: 100, max: 3000, nan: false, infinity: false);
    forAll(combine3(combine4(coord, coord, size, size), viewSide, viewSide), (v) {
      final view = Size(v.$2, v.$3);
      final rect = BRect.fromXYWH(v.$1.$1, v.$1.$2, v.$1.$3, v.$1.$4);
      final target = CameraDirector.targetFor(rect, view);
      expect(BoardGeometry.bounds.contains(target.center), isTrue);
      final t = BoardTransform(view, target.zoom, target.center);
      final topLeft = t.toBoard(Offset.zero);
      final bottomRight = t.toBoard(Offset(view.width, view.height));
      // An axis that fits entirely is letterboxed and centred; otherwise the view stays inside the board.
      if (bottomRight.x - topLeft.x < BoardSpec.width) {
        expect(topLeft.x, greaterThanOrEqualTo(-1e-6));
        expect(bottomRight.x, lessThanOrEqualTo(BoardSpec.width + 1e-6));
      }
      if (bottomRight.y - topLeft.y < BoardSpec.height) {
        expect(topLeft.y, greaterThanOrEqualTo(-1e-6));
        expect(bottomRight.y, lessThanOrEqualTo(BoardSpec.height + 1e-6));
      }
    });
  });
}
