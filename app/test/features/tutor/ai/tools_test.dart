import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('declarations', () {
    test('memory is offered only in Personal_Workspace sessions and search can be withheld', () {
      Set<String> names(List<ToolDeclaration> t) => {for (final d in t) d.name};
      final personal = names(tutorTools(withMemory: true));
      final teacher = names(tutorTools(withMemory: false));
      expect(personal, contains(ToolNames.updateMemory));
      expect(teacher, isNot(contains(ToolNames.updateMemory)));
      expect(
        names(tutorTools(withMemory: true, withSearch: false)),
        isNot(contains(ToolNames.searchSessionObservations)),
      );
      expect(personal.length, 13);
      // No tool reaches the network, other sessions or erases ink.
      expect(personal.where((n) => n.contains('erase') || n.contains('clear') || n.contains('fetch')), isEmpty);
    });

    test('every declaration is valid JSON Schema with only known required keys', () {
      for (final d in tutorTools(withMemory: true)) {
        final json = d.toJson();
        final params = json['parameters'] as Map;
        final required = (params['required'] as List).cast<String>();
        expect(required.every(d.parameters.containsKey), isTrue, reason: d.name);
        expect(d.optional.every(d.parameters.containsKey), isTrue, reason: d.name);
      }
    });
  });

  group('decodeToolCall', () {
    test('decodes board actions with defaults', () {
      final text =
          decodeToolCall(ToolNames.writeText, {'element_id': 'eq-1', 'x': 10, 'y': 20.5, 'text': 'x = 2'}).action
              as WriteText;
      expect(
        [text.elementId, text.at, text.text, text.size, text.color, text.speech],
        ['eq-1', const Pt(10, 20.5), 'x = 2', 32.0, BoardColor.ink, null],
      );

      final plot =
          decodeToolCall(ToolNames.plotFunction, {
                'element_id': 'p',
                'x': 0,
                'y': 0,
                'width': 400,
                'height': 300,
                'expression': 'x^2',
                'x_min': -2,
                'x_max': 2,
                'color': 'blue',
                'accompanying_speech': '  Here is the parabola. ',
              }).action
              as PlotFunction;
      expect(
        [plot.rect, plot.color, plot.speech, plot.yMin],
        [BRect.fromXYWH(0, 0, 400, 300), BoardColor.blue, 'Here is the parabola.', null],
      );

      final marks =
          decodeToolCall(ToolNames.markLandmarks, {
                'element_id': 'p',
                'landmarks': ['roots', 'roots', 'vertex'],
              }).action
              as MarkLandmarks;
      expect(marks.landmarks, ['roots', 'vertex']);
      expect(marks.elementId, 'p~roots+vertex');
    });

    test('decodes the other tools', () {
      expect(decodeToolCall(ToolNames.removeElement, {'element_id': 'a'}).action, isA<RemoveTutorElement>());
      expect(decodeToolCall(ToolNames.resumeExplanation, {}).action, isA<ResumeExplanation>());
      final point = decodeToolCall(ToolNames.pointAt, {'element_id': 'a', 'label': 'here'}).action as PointAt;
      expect([point.elementId, point.at, point.label], ['a', null, 'here']);
      final focus =
          decodeToolCall(ToolNames.focusViewport, {'x': 10, 'y': 10, 'width': 100, 'height': 50, 'zoom': 20}).action
              as FocusViewport;
      expect([focus.rect, focus.zoom], [BRect.fromXYWH(10, 10, 100, 50), 8.0]);
      final edits =
          decodeToolCall(ToolNames.updateMemory, {
                'edits': [
                  {'old_text': '', 'new_text': 'Likes graphs.'},
                ],
              }).action
              as UpdateMemory;
      expect(edits.edits.single.newText, 'Likes graphs.');
      final search =
          decodeToolCall(ToolNames.searchSessionObservations, {'from': '2026-01-01', 'to': '2026-02-01'}).action
              as SearchSessionObservations;
      expect([search.from, search.to, search.query], [DateTime.utc(2026), DateTime.utc(2026, 2), null]);
      final edit = decodeToolCall(ToolNames.editElement, {'element_id': 'a', 'text': 'new'}).action as EditTutorElement;
      expect([edit.changesContent, edit.changesGeometry], [true, false]);
    });

    test('rejects bad calls with a code instead of guessing', () {
      ToolDecodeError? err(String name, Map<String, Object?> args) => decodeToolCall(name, args).error;
      expect(err('erase_everything', {}), ToolDecodeError.unknownTool);
      expect(err(ToolNames.writeText, {'element_id': 'a', 'x': 1, 'text': 'hi'}), ToolDecodeError.missingArgument);
      expect(err(ToolNames.writeText, {'element_id': 'a', 'x': '1', 'y': 1, 'text': 'hi'}), ToolDecodeError.badType);
      expect(err(ToolNames.writeText, {'element_id': 'a b', 'x': 1, 'y': 1, 'text': 'hi'}), ToolDecodeError.badId);
      expect(
        err(ToolNames.writeText, {'element_id': 'a', 'x': 1, 'y': 1, 'text': 'hi', 'color': 'pink'}),
        ToolDecodeError.badValue,
      );
      expect(
        err(ToolNames.writeMath, {'element_id': 'a', 'x': 1, 'y': 1, 'latex': 'x' * 2049}),
        ToolDecodeError.tooLong,
      );
      expect(
        err(ToolNames.plotFunction, {
          'element_id': 'p',
          'x': 0,
          'y': 0,
          'width': 10,
          'height': 10,
          'expression': 'x',
          'x_min': 2,
          'x_max': 1,
        }),
        ToolDecodeError.badValue,
      );
      expect(
        err(ToolNames.plotFunction, {
          'element_id': 'p',
          'x': 0,
          'y': 0,
          'width': 10,
          'height': 10,
          'expression': 'x',
          'x_min': 1,
          'x_max': 2,
          'y_min': 0,
        }),
        ToolDecodeError.badValue,
      );
      expect(
        err(ToolNames.drawSvg, {'element_id': 'a', 'x': 0, 'y': 0, 'width': 0, 'height': 10, 'svg': '<svg/>'}),
        ToolDecodeError.badValue,
      );
      expect(err(ToolNames.editElement, {'element_id': 'a'}), ToolDecodeError.missingArgument);
      expect(err(ToolNames.pointAt, {}), ToolDecodeError.missingArgument);
      expect(err(ToolNames.updateSessionObservation, {'edits': []}), ToolDecodeError.badValue);
      expect(err(ToolNames.searchSessionObservations, {'from': '2026-02-30'}), ToolDecodeError.badValue);
      expect(err(ToolNames.searchSessionObservations, {}), ToolDecodeError.missingArgument);
    });
  });

  group('ReplyParser', () {
    test('the bare sentinel is silence; the sentinel with anything else is invalid', () {
      expect(ReplyParser.parse(const [TextPart('  <[IGNORE_TURN]>\n')]), isA<IgnoreReply>());
      expect(ReplyParser.parse(const [TextPart('<[IGNORE_'), TextPart('TURN]>')]), isA<IgnoreReply>());
      expect(ReplyParser.parse(const [TextPart('Sure. <[IGNORE_TURN]>')]), isA<InvalidReply>());
      expect(
        ReplyParser.parse(const [TextPart(kIgnoreTurnSentinel), FunctionCallPart(ToolNames.resumeExplanation, {})]),
        isA<InvalidReply>(),
      );
    });

    test('keeps order, drops undecodable calls and caps board actions at 50', () {
      final reply = ReplyParser.parse([
        const TextPart('First.'),
        const FunctionCallPart(ToolNames.removeElement, {'element_id': 'a'}),
        const TextPart('   '),
        const FunctionCallPart('nope', {}),
        for (var i = 0; i < 55; i++) FunctionCallPart(ToolNames.removeElement, {'element_id': 'e$i'}),
        const FunctionCallPart(ToolNames.resumeExplanation, {}),
        const TextPart('Last.'),
      ]) as ItemsReply;
      expect(reply.items.first, isA<ReplySpeech>());
      expect((reply.items.first as ReplySpeech).text, 'First.');
      expect(reply.items.whereType<ReplyAction>().where((a) => a.action is BoardAction).length, 50);
      expect(reply.items.last, isA<ReplySpeech>());
      expect(reply.items[reply.items.length - 2], isA<ReplyAction>()); // resume is not a board action, so it is kept
      expect(reply.rejected.map((r) => r.code), ['unknownTool', for (var i = 0; i < 6; i++) 'too_many_actions']);
    });
  });
}
