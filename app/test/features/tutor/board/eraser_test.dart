import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/eraser.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter_test/flutter_test.dart';

InkStroke line(String id, List<Pt> pts, {Origin origin = Origin.student}) =>
    InkStroke(id: id, origin: origin, points: pts, argb: 0xff000000, width: 2);

void main() {
  final horizontal = line('a', [for (var i = 0; i <= 10; i++) Pt(i * 10.0, 50)]);

  test('returns null when nothing is touched', () {
    expect(Eraser.apply(horizontal, const [Pt(0, 500)], 5), isNull);
  });

  test('splits a stroke and leaves a gap', () {
    final runs = Eraser.apply(horizontal, const [Pt(50, 40), Pt(50, 60)], 6)!;
    expect(runs.length, 2);
    expect(runs[0].points.last, const Pt(40, 50));
    expect(runs[1].points.first, const Pt(60, 50));
    expect(runs.map((r) => r.id), ['a.0', 'a.1']);
  });

  test('a fast swipe between two samples still erases', () {
    final runs = Eraser.apply(horizontal, const [Pt(50, 0), Pt(50, 100)], 3)!;
    expect(runs.length, 2);
  });

  test('a segment crossed without an endpoint inside is cut', () {
    final sparse = line('s', const [Pt(0, 0), Pt(10, 0), Pt(200, 0), Pt(210, 0)]);
    final runs = Eraser.apply(sparse, const [Pt(100, -20), Pt(100, 20)], 2)!;
    expect(runs.length, 2);
    expect(runs[0].points, const [Pt(0, 0), Pt(10, 0)]);
    expect(runs[1].points, const [Pt(200, 0), Pt(210, 0)]);
  });

  test('runs shorter than two points disappear', () {
    final runs = Eraser.apply(line('b', const [Pt(0, 0), Pt(10, 0), Pt(20, 0)]), const [Pt(10, 0)], 1)!;
    expect(runs, isEmpty);
  });

  test('works the same on tutor ink', () {
    final runs = Eraser.apply(line('t', horizontal.points, origin: Origin.tutor), const [Pt(50, 50)], 5)!;
    expect(runs.every((r) => r.origin == Origin.tutor), isTrue);
    expect(runs.length, 2);
  });

  test('eraseBoard splits strokes, removes rich elements whole and applies as one undoable step', () {
    final text = TextElement(
      id: 'txt',
      origin: Origin.tutor,
      rect: BRect.fromXYWH(300, 300, 100, 40),
      text: 'hi',
      size: 20,
      argb: 0xff000000,
    );
    var s = const BoardState.empty().apply(AddStroke(horizontal)).apply(AddElement(text));
    final op = Eraser.eraseBoard(s, const [Pt(50, 50), Pt(350, 320)], 4)!;
    expect(op.removedIds, containsAll(['a', 'txt']));
    s = s.apply(op);
    expect(s.elements.every((e) => e is InkStroke), isTrue);
    expect(s.registry, isEmpty);
    s = s.apply(const Undo());
    expect(s.elements.map((e) => e.id).toSet(), {'a', 'txt'});
    expect(Eraser.eraseBoard(s, const [Pt(900, 900)], 4), isNull);
  });
}
