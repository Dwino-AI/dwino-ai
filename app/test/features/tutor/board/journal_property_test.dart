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
import 'package:kiri_check/kiri_check.dart';

import '../../../helpers/fake_event_repository.dart';

class _TimedRepo extends FakeEventRepository {
  final FakeAsync async;
  final List<Duration> times = [];
  final Set<int> checkpoints = {};
  _TimedRepo(this.async);

  @override
  Future<void> appendBatch({required String sessionId, required List<SessionEvent> events, int? checkpointSeq}) {
    times.add(async.elapsed);
    if (checkpointSeq != null) checkpoints.add(checkpointSeq);
    return super.appendBatch(sessionId: sessionId, events: events, checkpointSeq: checkpointSeq);
  }
}

void _perform(BoardController board, int kind, int n) {
  final y = (n * 37 % 1100).toDouble();
  switch (kind % 8) {
    case 0 || 1 || 2:
      board.apply(
        AddStroke(
          InkStroke(
            id: 's$n',
            origin: Origin.student,
            points: [Pt(10.0 * (n % 100), y), Pt(10.0 * (n % 100) + 40, y + 20)],
            argb: 0,
            width: 4,
          ),
        ),
      );
    case 3:
      board.apply(
        AddElement(
          TextElement(
            id: 't$n',
            origin: Origin.tutor,
            rect: BRect.fromXYWH(50.0 * (n % 20), y, 120, 40),
            text: 'x$n',
            size: 20,
            argb: 0,
          ),
          turn: n,
        ),
      );
    case 4:
      board.undo();
    case 5:
      board.redo();
    case 6:
      final tutor = board.state.value.registry.keys;
      if (tutor.isNotEmpty) board.apply(RemoveElement(tutor.first));
      if (n % 7 == 0) board.clear();
    default:
      board.tool.value = BoardTool.eraser;
      board.beginStroke(Pt(10.0 * (n % 100) + 20, y + 10));
      board.extendStroke(Pt(10.0 * (n % 100) + 30, y + 15));
      board.endStroke();
  }
}

void main() {
  final timeline = list(combine2(integer(min: 0, max: 3000), integer(min: 0, max: 7)), minLength: 1, maxLength: 120);

  // Feature: dwino-ai-platform, Property 7: Board autosave batching and durability
  property('Feature: dwino-ai-platform, Property 7: flushes are 5 s apart and the last checkpoint plus later ops give the final board', () {
    forAll(timeline, (steps) {
      fakeAsync((async) {
        final repo = _TimedRepo(async);
        final board = BoardController(idPrefix: 'p');
        final journal = BoardJournal(
          writer: SessionEventWriter(
            events: repo,
            sessionId: 's',
            ownerId: 'u',
            deviceId: 'd',
            sinceStart: () => async.elapsed,
          ),
          applied: board.applied,
          committed: () => board.committedState,
          viewport: () => StoredViewport.initial,
          now: () => DateTime(2026).add(async.elapsed),
          encode: (BoardState s, StoredViewport v) async => Uint8List.fromList(CheckpointCodec.encodeSync(s, v)),
        );

        for (var i = 0; i < steps.length; i++) {
          async.elapse(Duration(milliseconds: steps[i].$1));
          _perform(board, steps[i].$2, i);
        }
        // Everything before the final flush came from timers: at least 5 s between them.
        for (var i = 1; i < repo.times.length; i++) {
          expect(repo.times[i] - repo.times[i - 1], greaterThanOrEqualTo(const Duration(seconds: 5)));
        }

        journal.flushNow();
        async.flushMicrotasks();
        expect(journal.pending, 0);

        BoardSnapshot? restored;
        BoardResume.load(
          repo,
          's',
          checkpointSeq: repo.checkpointSeq,
          decode: (b) async => CheckpointCodec.decodeSync(b),
        ).then((s) => restored = s);
        async.flushMicrotasks();

        final live = board.state.value;
        expect(restored, isNotNull);
        expect(restored!.state.elements, live.elements);
        expect(restored!.state.registry, live.registry);

        // Resuming from any earlier checkpoint (or none) and applying the later ops gives the same board.
        for (final seq in [0, ...repo.checkpoints]) {
          BoardSnapshot? fromEarlier;
          BoardResume.load(
            repo,
            's',
            checkpointSeq: seq,
            decode: (b) async => CheckpointCodec.decodeSync(b),
          ).then((s) => fromEarlier = s);
          async.flushMicrotasks();
          expect(fromEarlier!.state.elements, live.elements, reason: 'from checkpoint $seq');
          expect(fromEarlier!.state.registry, live.registry, reason: 'from checkpoint $seq');
        }
      });
    });
  });
}
