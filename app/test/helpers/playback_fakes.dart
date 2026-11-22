import 'dart:async';

import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';

/// A board that records what the engine asked of it.
class FakeBoard implements PlaybackBoard {
  @override
  BoardState state = const BoardState.empty();
  final events = <String>[];

  /// While set, [reveal] waits for it.
  Completer<void>? holdReveal;

  @override
  SkipReason? apply(BoardOp op) {
    final r = state.tryApply(op);
    events.add(r.skipped == null ? 'apply:${op.toJson()['op']}' : 'skip:${r.skipped!.name}');
    if (r.skipped != null) return r.skipped;
    state = r.state;
    return null;
  }

  @override
  void beginReply() => events.add('begin');

  @override
  Future<void> frame(BRect rect) async => events.add('frame');

  @override
  Future<void> reveal(List<String> ids, Duration duration) async {
    events.add('reveal:${ids.join(',')}');
    await holdReveal?.future;
  }

  @override
  void showPointer(Pt at, String? label) => events.add('pointer');

  @override
  void clearPointer() => events.add('clear_pointer');

  @override
  void freeze() => events.add('freeze');
}

/// A speech runner that finishes each run at once, or holds a run until [release] or [cancel].
class FakeSpeech implements SpeechRunner {
  final spoken = <List<String>>[];
  final log = <String>[];
  bool hold = false;
  Completer<SpeechOutcome>? _pending;
  List<String>? _chunks;

  /// With [hold], the chunk index at which a cancel lands.
  int interruptAt = 0;

  @override
  Future<SpeechOutcome> speak(List<String> chunks, {void Function(SpokenChunk chunk)? onSpoken}) {
    spoken.add(chunks);
    log.add('speak:${chunks.join('|')}');
    if (!hold) {
      for (final c in chunks) {
        onSpoken?.call(SpokenChunk(text: c, startedAt: DateTime.utc(2026), duration: const Duration(seconds: 1)));
      }
      return Future.value(SpeechOutcome(completed: true, finishedChunks: chunks.length));
    }
    _chunks = chunks;
    return (_pending = Completer<SpeechOutcome>()).future;
  }

  void release() {
    final c = _pending;
    _pending = null;
    c?.complete(SpeechOutcome(completed: true, finishedChunks: _chunks?.length ?? 0));
  }

  @override
  Future<void> cancel() async {
    log.add('cancel');
    final c = _pending;
    _pending = null;
    c?.complete(SpeechOutcome(completed: false, finishedChunks: interruptAt, interruptedChunk: interruptAt));
  }
}
