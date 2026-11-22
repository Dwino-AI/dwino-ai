import 'dart:async';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../../helpers/playback_fakes.dart';

/// Item kinds: 0 speech, 1 action without speech, 2 action with speech, 3 an invalid action (no speech).
ReplyItem _item(int kind, int i) => switch (kind) {
  0 => ReplySpeech('S$i a. S$i b.'),
  1 => _write('e$i'),
  2 => _write('e$i', speech: 'W$i a. W$i b.'),
  _ => ReplyAction(
    RemoveTutorElement(elementId: 'ghost$i'),
    FunctionCallPart('remove_element', {'element_id': 'ghost$i'}),
  ),
};

ReplyAction _write(String id, {String? speech}) => ReplyAction(
  WriteText(elementId: id, at: const Pt(10, 10), text: 'x', size: 24, color: BoardColor.ink, speech: speech),
  FunctionCallPart('write_text', {'element_id': id}),
);

/// A speech runner that logs every chunk it is asked to say into a shared order log, and holds the call number
/// [holdAt] until it is cancelled at chunk [interruptAt].
class _LoggedSpeech implements SpeechRunner {
  final List<String> order;
  final int? holdAt;
  final int interruptAt;
  int calls = 0;
  bool held = false;
  Completer<SpeechOutcome>? _pending;
  final spokenWhole = <String>[]; // chunks finished, in order

  _LoggedSpeech(this.order, {this.holdAt, this.interruptAt = 0});

  @override
  Future<SpeechOutcome> speak(List<String> chunks, {void Function(SpokenChunk chunk)? onSpoken}) {
    final call = calls++;
    order.add('speech:${chunks.join('|')}');
    if (call == holdAt) {
      held = true;
      final c = _pending = Completer<SpeechOutcome>();
      _chunks = chunks;
      return c.future;
    }
    spokenWhole.addAll(chunks);
    return Future.value(SpeechOutcome(completed: true, finishedChunks: chunks.length));
  }

  List<String> _chunks = const [];

  @override
  Future<void> cancel() async {
    final c = _pending;
    _pending = null;
    if (c == null) return;
    final at = interruptAt.clamp(0, _chunks.length - 1);
    spokenWhole.addAll(_chunks.sublist(0, at));
    c.complete(SpeechOutcome(completed: false, finishedChunks: at, interruptedChunk: at));
  }
}

Future<void> _yield() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

List<String> _expectedChunks(List<ReplyItem> items) => [
  for (final step in PlaybackEngine.stepsOf(items)) ...step.chunks,
];

void main() {
  final kinds = list(integer(min: 0, max: 3), minLength: 1, maxLength: 10);

  // Feature: dwino-ai-platform, Property 17: Playback executes in order and resumes correctly
  property('Feature: dwino-ai-platform, Property 17: items run in queue order, each finishing before the next', () {
    forAll(kinds, (ks) async {
      final items = [for (var i = 0; i < ks.length; i++) _item(ks[i], i)];
      final order = <String>[];
      final board = FakeBoard();
      final speech = _LoggedSpeech(order);
      final engine = PlaybackEngine(board: board, speech: speech, onApplied: (a, idx) => order.add('apply:$idx'));
      final result = await engine.play(items);
      expect(result.completed, isTrue);
      // Every apply and every speech call belongs to an item; the item index never goes backwards.
      var last = -1;
      var speechIndex = 0;
      final speechItems = [
        for (var i = 0; i < ks.length; i++)
          if (ks[i] == 0 || ks[i] == 2) i,
      ];
      for (final e in order) {
        int idx;
        if (e.startsWith('apply:')) {
          idx = int.parse(e.substring(6));
        } else {
          idx = speechItems[speechIndex++];
        }
        expect(idx >= last, isTrue, reason: 'step for item $idx after item $last');
        last = idx;
      }
      // All the speech was said, in order.
      expect(speech.spokenWhole, _expectedChunks(items));
    });
  });

  property('Feature: dwino-ai-platform, Property 17: after a halt, completed actions stay and the interrupted chunk plays again, once', () {
    forAll(combine3(kinds, integer(min: 0, max: 12), integer(min: 0, max: 3)), (v) async {
      final (ks, haltAt, chunkAt) = v;
      final items = [for (var i = 0; i < ks.length; i++) _item(ks[i], i)];
      final expectedAll = _expectedChunks(items);

      // The same reply without a halt, for the final board.
      final reference = FakeBoard();
      await PlaybackEngine(board: reference, speech: _LoggedSpeech([])).play(items);

      final order = <String>[];
      final board = FakeBoard();
      final speech = _LoggedSpeech(order, holdAt: haltAt, interruptAt: chunkAt);
      final engine = PlaybackEngine(board: board, speech: speech);
      final running = engine.play(items);
      await _yield();
      if (!speech.held) {
        // The reply has fewer speech calls than the halt point: it simply completed.
        expect((await running).completed, isTrue);
        return;
      }
      final before = board.state;
      final suspended = (await engine.suspend())!;
      final result = await running;
      expect(result.completed, isFalse);
      // Drawn content is untouched by the halt.
      expect(board.state.elements, before.elements);
      expect(board.state.registry.keys.toSet(), before.registry.keys.toSet());

      // Resuming plays the interrupted chunk and everything after it, exactly once.
      final spokenBefore = [...speech.spokenWhole];
      final resumeSpeech = _LoggedSpeech([]);
      final resumed = await PlaybackEngine(board: board, speech: resumeSpeech).resume(suspended);
      expect(resumed.completed, isTrue);
      expect([...spokenBefore, ...resumeSpeech.spokenWhole], expectedAll);
      // The board ends as it would have without the interruption.
      expect(board.state.registry.keys.toSet(), reference.state.registry.keys.toSet());
      expect(board.state.elements, reference.state.elements);
    });
  });
}
