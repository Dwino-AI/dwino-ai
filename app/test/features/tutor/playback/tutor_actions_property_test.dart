import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/action_translator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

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

/// Any id a call might use: ids the Tutor may create, ids of Student ink, and ids that exist nowhere.
final _id = constantFrom(['t0', 't1', 't2', 't3', 's1', 's2', 's3', 'nope']);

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

final _calls = list(
  combine3(integer(min: 0, max: 6), _id, float(min: -500, max: 1900, nan: false, infinity: false)),
  minLength: 1,
  maxLength: 30,
);

void main() {
  // Feature: dwino-ai-platform, Property 3: Tutor operations only touch Tutor elements
  property('Feature: dwino-ai-platform, Property 3: Student ink is untouched, the registry holds only Tutor-created ids, bad ids are skipped', () {
    forAll(_calls, (cs) {
      final ink = _withStudentInk();
      var state = ink;
      final created = <String>{};
      for (final (kind, id, n) in cs) {
        final before = state;
        final effect = translateAction(_action(kind, id, n).action as BoardAction, state);
        var changed = false;
        if (effect is OpsEffect) {
          for (final op in effect.ops) {
            final r = state.tryApply(op);
            if (r.skipped == null) {
              state = r.state;
              changed = true;
              if (op is AddElement) created.add(op.element.id);
            }
          }
        }
        // A call that names an id the Tutor did not create (a Student stroke or an unknown id) changes nothing,
        // unless it is a write or a plot that creates that id fresh.
        final creates = kind == 0 || kind == 1;
        final targetsStudent = _studentIds.contains(id);
        if (targetsStudent || (!creates && !created.contains(id) && !before.registry.containsKey(id))) {
          expect(changed, isFalse, reason: 'kind $kind on $id');
          expect(state.elements, before.elements);
        }
      }
      // Every Student stroke is exactly as before, in the same order.
      final strokes = [
        for (final e in state.elements)
          if (e.origin == Origin.student) e,
      ];
      expect(strokes, [for (final e in ink.elements) e]);
      // The registry only knows elements the Tutor created.
      expect(state.registry.keys.every(created.contains), isTrue);
      expect(state.registry.keys.any(_studentIds.contains), isFalse);
      // A created id is never reused for a second element.
      final ids = [for (final e in state.elements) e.id];
      expect(ids.toSet().length, ids.length);
    });
  });
}
