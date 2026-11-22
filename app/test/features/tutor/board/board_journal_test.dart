import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_journal.dart';
import 'package:dwino_ai/features/tutor/board/board_resume.dart';
import 'package:dwino_ai/features/tutor/board/checkpoint_codec.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_event_repository.dart';

Future<Uint8List> _encode(BoardState s, StoredViewport v) async => CheckpointCodec.encodeSync(s, v);

InkStroke _stroke(String id) =>
    InkStroke(id: id, origin: Origin.student, points: const [Pt(1, 1), Pt(9, 9)], argb: 0, width: 4);

class _Rig {
  final FakeAsync? async;
  _Rig([this.async]);
  final FakeEventRepository repo = FakeEventRepository();
  late final SessionEventWriter writer = SessionEventWriter(
    events: repo,
    sessionId: 's',
    ownerId: 'u',
    deviceId: 'd',
    sinceStart: () => Duration.zero,
  );
  final BoardController board = BoardController(idPrefix: 'x');
  late final BoardJournal journal = BoardJournal(
    writer: writer,
    applied: board.applied,
    committed: () => board.committedState,
    viewport: () => const StoredViewport(1, Pt(800, 600)),
    now: () => DateTime(2026).add(async?.elapsed ?? Duration.zero),
    encode: _encode,
  );
}

void main() {
  test('ops are written once per 5 seconds as one event', () {
    fakeAsync((async) {
      final r = _Rig(async);
      r.journal;
      for (var i = 0; i < 3; i++) {
        r.board.apply(AddStroke(_stroke('a$i')));
      }
      async.elapse(const Duration(seconds: 4));
      expect(r.repo.docs, isEmpty);
      async.elapse(const Duration(seconds: 2));
      final events = r.repo.sorted;
      expect(events, hasLength(1));
      final payload = events.single.payload as BoardOpsPayload;
      expect(payload.ops, hasLength(3));
      expect(payload.toRevision - payload.fromRevision, 3);
      expect(r.repo.lastSeq, 1);
    });
  });

  test('timer flushes are at least 5 seconds apart while ops keep arriving', () {
    fakeAsync((async) {
      final r = _Rig(async);
      r.journal;
      final flushTimes = <Duration>[];
      var seen = 0;
      for (var i = 0; i < 40; i++) {
        r.board.apply(AddStroke(_stroke('a$i')));
        async.elapse(const Duration(seconds: 1));
        if (r.repo.batches > seen) {
          seen = r.repo.batches;
          flushTimes.add(async.elapsed);
        }
      }
      expect(flushTimes.length, greaterThan(3));
      for (var i = 1; i < flushTimes.length; i++) {
        expect(flushTimes[i] - flushTimes[i - 1], greaterThanOrEqualTo(const Duration(seconds: 5)));
      }
    });
  });

  test('flushNow writes the ops and a checkpoint that resume can load, undo included', () {
    fakeAsync((async) {
      final r = _Rig(async);
      r.journal;
      r.board.apply(AddStroke(_stroke('a')));
      r.board.apply(AddStroke(_stroke('b')));
      r.board.undo();
      r.journal.flushNow();
      async.flushMicrotasks();
      expect(r.repo.checkpointSeq, 2);
      // Edits after the checkpoint: an undo of something from before it, replayed without history.
      r.board.apply(AddStroke(_stroke('c')));
      r.board.undo();
      r.board.undo();
      r.journal.flushNow();
      async.flushMicrotasks();

      BoardSnapshot? loaded;
      BoardResume.load(
        r.repo,
        's',
        checkpointSeq: r.repo.checkpointSeq,
        decode: (b) async => CheckpointCodec.decodeSync(b),
      ).then((s) => loaded = s);
      async.flushMicrotasks();
      expect(loaded!.state.elements.map((e) => e.id), r.board.state.value.elements.map((e) => e.id));
      expect(loaded!.state.elements, isEmpty);
    });
  });

  test('a checkpoint follows 200 ops', () {
    fakeAsync((async) {
      final r = _Rig(async);
      r.journal;
      for (var i = 0; i < 200; i++) {
        r.board.apply(AddStroke(_stroke('a$i')));
      }
      async.elapse(const Duration(seconds: 6));
      expect(r.repo.checkpointSeq, 2);
    });
  });

  test('a failed write keeps the ops and retries them in order', () {
    fakeAsync((async) {
      final r = _Rig(async);
      final errors = <Object>[];
      r.journal.onWriteError = errors.add;
      r.repo.failures.add(StateError('offline'));
      r.board.apply(AddStroke(_stroke('a')));
      async.elapse(const Duration(seconds: 6));
      expect(errors, hasLength(1));
      expect(r.repo.docs, isEmpty);
      r.board.apply(AddStroke(_stroke('b')));
      async.elapse(const Duration(minutes: 1));
      final ops = (r.repo.sorted.first.payload as BoardOpsPayload).ops;
      expect([for (final o in ops) (o['e'] as Map)['id']], ['a', 'b']);
      // The failed attempt used no sequence number that stays missing.
      expect(r.repo.sorted.first.seq, 1);
    });
  });

  test('offline writes keep being issued in order although the server never acknowledges them', () {
    fakeAsync((async) {
      final r = _Rig(async);
      r.repo.offline = true;
      r.journal;
      r.board.apply(AddStroke(_stroke('a')));
      async.elapse(const Duration(seconds: 6));
      r.board.apply(AddStroke(_stroke('b')));
      async.elapse(const Duration(seconds: 6));
      r.journal.flushNow();
      async.flushMicrotasks();
      expect(r.repo.batches, 3);
      expect(r.journal.pending, 0);
      expect([for (final e in r.repo.sorted) e.seq], [1, 2, 3]); // two op events, then the checkpoint
      expect(r.repo.sorted.last.isHeavy, isTrue);
    });
  });

  test('resume without a readable checkpoint replays every op', () async {
    final r = _Rig();
    r.journal;
    r.board.apply(AddStroke(_stroke('a')));
    r.board.apply(AddStroke(_stroke('b')));
    await r.journal.flushNow();
    r.repo.docs.removeWhere((_, e) => e.isHeavy);
    final loaded = await BoardResume.load(r.repo, 's', checkpointSeq: r.repo.checkpointSeq);
    expect(loaded.state.elements.map((e) => e.id), ['a', 'b']);
  });

  test('codec round trips state and viewport and rejects garbage', () {
    final state = const BoardState.empty()
        .apply(AddStroke(_stroke('a')))
        .apply(
          AddElement(
            TextElement(
              id: 't',
              origin: Origin.tutor,
              rect: BRect.fromXYWH(10, 10, 100, 40),
              text: 'hi',
              size: 20,
              argb: 0,
            ),
            turn: 3,
          ),
        );
    const viewport = StoredViewport(2.5, Pt(300, 200));
    final back = CheckpointCodec.decodeSync(CheckpointCodec.encodeSync(state, viewport))!;
    expect(back.viewport, viewport);
    expect(back.state.toJson(), state.toJson());
    expect(CheckpointCodec.decodeSync(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('the isolate and chunked encoders produce a readable checkpoint', () async {
    final state = const BoardState.empty().apply(AddStroke(_stroke('a')));
    final viaIsolate = await CheckpointCodec.encode(state, StoredViewport.initial);
    expect(CheckpointCodec.decodeSync(viaIsolate)!.state.toJson(), state.toJson());
    final decoded = await CheckpointCodec.decode(viaIsolate);
    expect(decoded!.state.toJson(), state.toJson());
  });
}
