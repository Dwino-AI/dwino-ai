import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../../helpers/playback_fakes.dart';

const _studentIds = ['s1', 's2', 's3'];

BoardState _withStudentInk() {
  var state = const BoardState.empty();
  for (final id in _studentIds) {
    state = state.apply(
      AddStroke(
        InkStroke(
          id: id,
          origin: Origin.student,
          points: [const Pt(10, 10), Pt(50.0 + id.codeUnitAt(1), 80)],
          argb: 0,
          width: 4,
        ),
      ),
    );
  }
  return state;
}


ReplyAction _call(String name, TutorAction a) => ReplyAction(a, FunctionCallPart(name, const {}));

/// kind: 0 write, 1 plot, 2 edit, 3 remove, 4 mark landmarks, 5 point, 6 focus.
ReplyAction _action(int kind, String id, double n) {
  switch (kind) {
    case 0:
      return _call('write_text', WriteText(elementId: id, at: Pt(n, n), text: 'x', size: 24, color: BoardColor.ink));
    case 1:
      return _call(
        'plot_function',
        PlotFunction(
          elementId: id,
          rect: BRect.fromXYWH(n, n, 300, 200),
          expression: 'x^2 - 4',
          xMin: -5,
          xMax: 5,
          color: BoardColor.blue,
        ),
      );
    case 2:
      return _call('edit_element', EditTutorElement(elementId: id, x: n, text: 'edited'));
    case 3:
      return _call('remove_element', RemoveTutorElement(elementId: id));
    case 4:
      return _call('mark_landmarks', MarkLandmarks(targetId: id, landmarks: const ['roots'], color: BoardColor.red));
    case 5:
      return _call('point_at', PointAt(elementId: id));
    default:
      return _call('focus_viewport', FocusViewport(elementId: id));
  }
}

void main() {
  // Feature: dwino-ai-platform, Property 4: Invalid actions are isolated
  property('Feature: dwino-ai-platform, Property 4: the board equals the one made from the valid actions alone', () {
    // Per call: valid (a fresh write or plot) or invalid (several kinds of mistake).
    final plan = list(combine2(integer(min: 0, max: 6), integer(min: 0, max: 99)), minLength: 1, maxLength: 24);
    forAll(plan, (steps) async {
      final all = <ReplyItem>[];
      final validOnly = <ReplyItem>[];
      for (var i = 0; i < steps.length; i++) {
        final (kind, n) = steps[i];
        final x = 20.0 + n * 10;
        final ReplyAction action;
        var valid = false;
        switch (kind) {
          case 0:
            action = _action(0, 'w$i', x);
            valid = true;
          case 1:
            action = _action(1, 'p$i', x);
            valid = true;
          case 2:
            action = _action(3, 'ghost$i', x); // remove an unknown id
          case 3:
            action = _action(2, 's1', x); // edit Student ink
          case 4:
            action = _call(
              'plot_function',
              PlotFunction(
                elementId: 'bad$i',
                rect: const BRect.fromLTRB(0, 0, 100, 100),
                expression: '((x',
                xMin: 0,
                xMax: 1,
                color: BoardColor.ink,
              ),
            );
          case 5:
            action = _action(4, 'ghost$i', x); // landmarks on an unknown plot
          default:
            action = _action(0, 's2', x); // write over a Student id
        }
        all.add(action);
        if (valid) validOnly.add(action);
      }
      Future<BoardState> run(List<ReplyItem> items) async {
        final board = FakeBoard()..state = _withStudentInk();
        await PlaybackEngine(board: board, speech: FakeSpeech()).play(items);
        return board.state;
      }

      final full = await run(all);
      final clean = await run(validOnly);
      expect(full.elements, clean.elements);
      expect(full.registry.keys.toList(), clean.registry.keys.toList());
    });
  });
}
