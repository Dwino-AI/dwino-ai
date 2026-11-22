import 'dart:ui';

import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_overlays.dart';
import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/board_playback_adapter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BoardController board;
  late CameraDirector camera;
  late BoardOverlays overlays;
  late BoardPlaybackAdapter adapter;
  var reduced = false;

  setUp(() {
    reduced = false;
    board = BoardController(idPrefix: 't');
    board.viewport.viewSize = const Size(800, 600);
    camera = CameraDirector(viewport: board.viewport, vsync: const TestVSync());
    overlays = BoardOverlays();
    adapter = BoardPlaybackAdapter(
      board: board,
      camera: camera,
      overlays: overlays,
      vsync: const TestVSync(),
      reducedMotion: () => reduced,
    );
  });

  tearDown(() {
    adapter.dispose();
    camera.dispose();
    board.dispose();
    overlays.dispose();
  });

  TextElement text(String id) =>
      TextElement(id: id, origin: Origin.tutor, rect: BRect.fromXYWH(10, 10, 100, 40), text: 'x', size: 24, argb: 0);

  testWidgets('ops go to the board and show in its state', (tester) async {
    expect(adapter.apply(AddElement(text('a'))), isNull);
    expect(adapter.state.elements.single.id, 'a');
  });

  testWidgets('a reveal fades its elements in and ends with them fully visible', (tester) async {
    var done = false;
    adapter.reveal(['a'], const Duration(milliseconds: 400)).then((_) => done = true);
    expect(overlays.reveal.value['a'], 0);
    await tester.pump(); // the ticker starts on the first frame
    await tester.pump(const Duration(milliseconds: 200));
    expect(overlays.reveal.value['a'], inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(done, isTrue);
    expect(overlays.reveal.value, isEmpty);
  });

  testWidgets('freeze ends a running reveal at once and keeps the content visible', (tester) async {
    var done = false;
    adapter.reveal(['a'], const Duration(seconds: 2)).then((_) => done = true);
    await tester.pump(const Duration(milliseconds: 100));
    adapter.freeze();
    await tester.pump();
    expect(done, isTrue);
    expect(overlays.reveal.value, isEmpty);
  });

  testWidgets('reduced motion and a zero duration reveal at once', (tester) async {
    reduced = true;
    await adapter.reveal(['a'], const Duration(milliseconds: 400));
    expect(overlays.reveal.value, isEmpty);
    reduced = false;
    await adapter.reveal(['a'], Duration.zero);
    expect(overlays.reveal.value, isEmpty);
  });

  testWidgets('the pointer shows and clears', (tester) async {
    adapter.showPointer(const Pt(100, 200), 'here');
    expect(overlays.pointer.value?.at, const Pt(100, 200));
    expect(overlays.pointer.value?.label, 'here');
    adapter.clearPointer();
    expect(overlays.pointer.value, isNull);
  });

  testWidgets('student drawing announces ink and changes; Tutor ops announce neither', (tester) async {
    var ink = 0;
    final changes = <BoardOp>[];
    board.studentInk.listen((_) => ink++);
    board.studentApplied.listen(changes.add);
    adapter.apply(AddElement(text('t')));
    expect(ink, 0);
    expect(changes, isEmpty);
    board.beginStroke(const Pt(10, 10));
    board.extendStroke(const Pt(100, 100));
    board.endStroke();
    expect(ink, 1);
    expect(changes.single, isA<AddStroke>());
    board.undo();
    expect(changes.last, isA<Undo>());
  });
}
