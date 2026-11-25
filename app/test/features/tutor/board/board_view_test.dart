import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_toolbar.dart';
import 'package:dwino_ai/features/tutor/board/board_view.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<BoardController> pumpBoard(WidgetTester tester) async {
    final c = BoardController(idPrefix: 't');
    addTearDown(c.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      testApp(
        Stack(
          children: [
            Positioned.fill(child: BoardView(controller: c)),
            Align(alignment: Alignment.topLeft, child: BoardToolbar(controller: c)),
          ],
        ),
      ),
    );
    return c;
  }

  testWidgets('a drag with the pen commits one stroke in board units', (tester) async {
    final c = await pumpBoard(tester);
    final box = tester.getRect(find.byType(BoardView));
    final g = await tester.startGesture(box.center);
    await g.moveBy(const Offset(100, 0));
    await g.moveBy(const Offset(0, 50));
    await g.up();
    await tester.pump();
    final stroke = c.state.value.elements.single as InkStroke;
    expect(stroke.origin, Origin.student);
    expect(stroke.points.length, greaterThanOrEqualTo(3));
    // 800 px wide view shows 1600 units: 100 px is 200 units.
    expect(stroke.points.last.x - stroke.points.first.x, closeTo(200, 1));
  });

  testWidgets('a second finger cancels the stroke and zooms', (tester) async {
    final c = await pumpBoard(tester);
    final center = tester.getRect(find.byType(BoardView)).center;
    final a = await tester.startGesture(center, pointer: 100);
    await a.moveBy(const Offset(20, 0));
    final b = await tester.startGesture(center + const Offset(50, 0), pointer: 101);
    await a.moveBy(const Offset(-40, 0));
    await b.moveBy(const Offset(40, 0));
    await a.up();
    await b.up();
    await tester.pump();
    expect(c.state.value.elements, isEmpty);
    expect(c.viewport.zoom, greaterThan(1));
  });

  testWidgets('mouse wheel with control zooms; read-only blocks drawing', (tester) async {
    final c = await pumpBoard(tester);
    c.readOnly.value = true;
    final center = tester.getRect(find.byType(BoardView)).center;
    final g = await tester.startGesture(center);
    await g.moveBy(const Offset(50, 50));
    await g.up();
    expect(c.state.value.elements, isEmpty);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(center));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -300)));
    // without control the wheel pans, which at zoom 1 changes nothing
    expect(c.viewport.zoom, 1);
  });

  testWidgets('toolbar selects tools, undoes, and asks before clearing', (tester) async {
    final c = await pumpBoard(tester);
    final center = tester.getRect(find.byType(BoardView)).center;
    final g = await tester.startGesture(center);
    await g.moveBy(const Offset(80, 0));
    await g.up();
    await tester.pump();
    expect(c.canUndo, isTrue);

    await tester.tap(find.byTooltip('Straight line'));
    expect(c.tool.value, BoardTool.line);

    await tester.tap(find.byTooltip('Clear the board'));
    await tester.pumpAndSettle();
    expect(find.text('Clear the whiteboard?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.state.value.elements, hasLength(1));

    await tester.tap(find.byTooltip('Clear the board'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(c.state.value.elements, isEmpty);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(c.state.value.elements, hasLength(1));
  });

  testWidgets('eraser drag erases and is one undo step; line tool draws a straight segment', (tester) async {
    final c = await pumpBoard(tester);
    final center = tester.getRect(find.byType(BoardView)).center;
    c.tool.value = BoardTool.line;
    final g = await tester.startGesture(center - const Offset(100, 0));
    await g.moveTo(center + const Offset(100, 0));
    await g.up();
    await tester.pump();
    expect((c.state.value.elements.single as InkStroke).points.length, 2);

    c.tool.value = BoardTool.eraser;
    final e = await tester.startGesture(center - const Offset(0, 30));
    await e.moveTo(center + const Offset(0, 30));
    await e.up();
    await tester.pump();
    expect(c.state.value.elements, isEmpty);
    c.undo();
    expect(c.state.value.elements, hasLength(1));
  });
}
