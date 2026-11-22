import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter_test/flutter_test.dart';

InkStroke stroke(String id, {Origin origin = Origin.student, List<Pt>? points}) =>
    InkStroke(id: id, origin: origin, points: points ?? const [Pt(1, 1), Pt(5, 5)], argb: 0xff000000, width: 3);

TextElement text(String id, BRect rect) =>
    TextElement(id: id, origin: Origin.tutor, rect: rect, text: 'x', size: 24, argb: 0xff000000);

void main() {
  group('BoardGeometry', () {
    test('keeps in-bounds rectangles unchanged and shifts others inside', () {
      const inside = BRect.fromLTRB(10, 10, 100, 100);
      expect(BoardGeometry.clampRect(inside), same(inside));
      final shifted = BoardGeometry.clampRect(BRect.fromXYWH(1550, -20, 100, 50))!;
      expect(shifted, const BRect.fromLTRB(1500, 0, 1600, 50));
      final huge = BoardGeometry.clampRect(BRect.fromXYWH(-5, -5, 5000, 5000))!;
      expect(huge, BoardGeometry.bounds);
    });

    test('rejects non-finite input', () {
      expect(BoardGeometry.clampPoint(const Pt(double.nan, 1)), isNull);
      expect(BoardGeometry.clampRect(BRect.fromXYWH(double.infinity, 0, 1, 1)), isNull);
    });
  });

  group('BoardState', () {
    test('student strokes are added, clamped, and duplicates skipped', () {
      var s = const BoardState.empty().apply(AddStroke(stroke('a', points: const [Pt(-10, 5), Pt(2000, 5)])));
      expect((s.elements.single as InkStroke).points, const [Pt(0, 5), Pt(1600, 5)]);
      final r = s.tryApply(AddStroke(stroke('a')));
      expect(r.skipped, SkipReason.duplicateId);
      expect(r.state, same(s));
      s = s.apply(AddStroke(stroke('b')));
      expect(s.revision, 2);
    });

    test('tutor ops only address tutor elements', () {
      var s = const BoardState.empty().apply(AddStroke(stroke('ink')));
      expect(s.tryApply(const RemoveElement('ink')).skipped, SkipReason.unknownId);
      expect(s.tryApply(EditElement('ink', rect: const BRect.fromLTRB(0, 0, 5, 5))).skipped, SkipReason.unknownId);
      s = s.apply(AddElement(text('t', BRect.fromXYWH(1500, 1100, 300, 300))));
      expect(s.registry.keys, ['t']);
      expect(s.elementById('t')!.bounds, const BRect.fromLTRB(1300, 900, 1600, 1200));
      expect(s.tryApply(AddElement(text('t', BoardGeometry.bounds))).skipped, SkipReason.duplicateId);
      expect(s.tryApply(AddElement(text('ink', BoardGeometry.bounds))).skipped, SkipReason.duplicateId);
      final removed = s.apply(const RemoveElement('t'));
      expect(removed.registry, isEmpty);
      expect(removed.elements.single.id, 'ink');
    });

    test('landmarks need a registered target and go away with it', () {
      var s = const BoardState.empty();
      const marker = LandmarkElement(
        id: 'm',
        origin: Origin.tutor,
        targetId: 'p',
        name: 'roots',
        markers: [Marker(Pt(5, 5), 'x=1')],
        argb: 0xff000000,
      );
      expect(s.tryApply(const AddElement(marker)).skipped, SkipReason.invalid);
      s = s
          .apply(
            AddElement(
              PlotElement(
                id: 'p',
                origin: Origin.tutor,
                rect: BRect.fromXYWH(0, 0, 100, 100),
                expression: 'x',
                xMin: -1,
                xMax: 1,
                argb: 0xff000000,
              ),
            ),
          )
          .apply(const AddElement(marker));
      expect(s.elements.length, 2);
      expect(s.apply(const RemoveElement('p')).elements, isEmpty);
    });

    test('undo and redo only move student history', () {
      var s = const BoardState.empty().apply(AddStroke(stroke('a')));
      s = s.apply(AddElement(text('t', BoardGeometry.bounds))).apply(AddStroke(stroke('b')));
      s = s.apply(const Undo());
      expect(s.elements.map((e) => e.id), ['a', 't']);
      s = s.apply(const Redo());
      expect(s.elements.map((e) => e.id), ['a', 't', 'b']);
      s = s.apply(const Undo()).apply(const Undo());
      expect(s.elements.map((e) => e.id), ['t']);
      expect(s.tryApply(const Undo()).skipped, SkipReason.nothingToUndo);
      s = s.apply(AddStroke(stroke('c')));
      expect(s.canRedo, isFalse);
    });

    test('clear can be undone and restores the registry', () {
      var s = const BoardState.empty().apply(AddStroke(stroke('a'))).apply(AddElement(text('t', BoardGeometry.bounds)));
      s = s.apply(const Clear());
      expect(s.elements, isEmpty);
      expect(s.registry, isEmpty);
      s = s.apply(const Undo());
      expect(s.elements.map((e) => e.id), ['a', 't']);
      expect(s.registry.keys, ['t']);
    });

    test('replace strokes removes ids and adds runs', () {
      var s = const BoardState.empty().apply(AddStroke(stroke('a')));
      s = s.apply(ReplaceStrokes(removedIds: const ['a'], added: [stroke('a1'), stroke('a2')]));
      expect(s.elements.map((e) => e.id), ['a1', 'a2']);
      s = s.apply(const Undo());
      expect(s.elements.map((e) => e.id), ['a']);
    });

    test('ops and state survive JSON', () {
      final ops = <BoardOp>[
        AddStroke(stroke('a')),
        AddElement(text('t', BoardGeometry.bounds), turn: 2),
        const EditElement('t', rect: BRect.fromLTRB(0, 0, 10, 10)),
        ReplaceStrokes(removedIds: const ['a'], added: [stroke('a1')]),
        const Clear(),
        const Undo(),
        const Redo(),
        const RemoveElement('t'),
      ];
      var s = const BoardState.empty();
      for (final op in ops) {
        final decoded = BoardOp.fromJson(op.toJson())!;
        expect(decoded.toJson(), op.toJson());
        s = s.apply(decoded);
      }
      final restored = BoardState.fromJson(s.toJson())!;
      expect(restored.toJson(), s.toJson());
      expect(BoardOp.fromJson({'op': 'nope'}), isNull);
    });
  });
}
