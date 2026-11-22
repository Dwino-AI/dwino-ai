import 'dart:async';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/playback_fakes.dart';

ReplyAction _write(String id, {String? speech, String text = 'x'}) {
  final action = WriteText(
    elementId: id,
    at: const Pt(100, 100),
    text: text,
    size: 32,
    color: BoardColor.ink,
    speech: speech,
  );
  return ReplyAction(action, FunctionCallPart('write_text', {'element_id': id}));
}

ReplyAction _remove(String id) =>
    ReplyAction(RemoveTutorElement(elementId: id), FunctionCallPart('remove_element', {'element_id': id}));

void main() {
  late FakeBoard board;
  late FakeSpeech speech;
  late PlaybackEngine engine;
  final skipped = <String>[];

  setUp(() {
    board = FakeBoard();
    speech = FakeSpeech();
    skipped.clear();
    engine = PlaybackEngine(board: board, speech: speech, onSkipped: (a, c) => skipped.add('$a:$c'));
  });

  test('items play in order: speech, then an action with its speech, then speech', () async {
    final result = await engine.play([
      const ReplySpeech('First. Second.'),
      _write('a', speech: 'Writing now.'),
      const ReplySpeech('Done.'),
    ]);
    expect(result.completed, isTrue);
    expect(speech.spoken, [
      ['First.', 'Second.'],
      ['Writing now.'],
      ['Done.'],
    ]);
    expect(board.events, ['begin', 'frame', 'apply:add_element', 'reveal:a']);
    expect(board.state.registry.keys, ['a']);
  });

  test('an invalid action is skipped and the rest of the reply goes on', () async {
    final result = await engine.play([_remove('ghost'), _write('b', speech: 'Hello.'), _write('b')]);
    expect(result.applied, ['write_text']);
    expect(skipped, ['remove_element:unknown_id', 'write_text:duplicate_id']);
    expect(board.state.registry.keys, ['b']);
    expect(speech.spoken, [
      ['Hello.'],
    ]);
  });

  test('a halt keeps drawn content and resumes from the interrupted chunk, once', () async {
    speech.hold = true;
    final running = engine.play([const ReplySpeech('One. Two. Three.'), _write('a'), const ReplySpeech('Last.')]);
    await Future<void>.delayed(Duration.zero);
    speech.interruptAt = 1; // halted while "Two." plays
    final suspended = (await engine.suspend())!;
    final result = await running;
    expect(result.completed, isFalse);
    expect(suspended.interruptedChunk, 'Two.');
    expect(suspended.stepsRemaining, 2);
    expect(board.events, contains('freeze'));
    expect(board.state.registry, isEmpty); // the write step had not started

    speech.hold = false;
    speech.spoken.clear();
    final resumed = await engine.resume(suspended);
    expect(resumed.completed, isTrue);
    expect(speech.spoken, [
      ['Two.', 'Three.'],
      ['Last.'],
    ]);
    expect(board.state.registry.keys, ['a']);
  });

  test('a step that had finished when the halt came is not played again', () async {
    final hold = board.holdReveal = Completer<void>();
    final running = engine.play([_write('a', speech: 'Hi.'), const ReplySpeech('Next.')]);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final suspended = engine.suspend();
    hold.complete();
    final s = (await suspended)!;
    await running;
    // The speech of step one had already finished; only the reveal was running. The next step is all that is left.
    expect(s.steps.map((p) => p.item is ReplySpeech), [true]);
    expect(s.completedActions, ['write_text']);
  });

  test('a suspended action whose op was applied is not applied again on resume', () async {
    speech.hold = true;
    final running = engine.play([_write('a', speech: 'Hi there.')]);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final suspended = (await engine.suspend())!;
    await running;
    expect(suspended.firstApplied, isTrue);
    speech.hold = false;
    board.events.clear();
    await engine.resume(suspended);
    expect(board.events.where((e) => e.startsWith('apply')), isEmpty);
    expect(speech.spoken.last, ['Hi there.']);
  });
}
