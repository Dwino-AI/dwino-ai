import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:kiri_check/kiri_check.dart';

import '../../../helpers/fake_event_repository.dart';
import '../../../helpers/fake_session_repository.dart';
import '../../../helpers/playback_fakes.dart';
import '../../../helpers/tutor_session_fakes.dart';

/// A board with Student ink and Tutor elements, from a seed.
BoardState _board(int strokes, int tutorElements) {
  var s = const BoardState.empty();
  for (var i = 0; i < strokes; i++) {
    s = s.apply(
      AddStroke(
        InkStroke(
          id: 's$i',
          origin: Origin.student,
          points: [Pt(i * 10.0, 5), Pt(i * 10.0 + 30, 90)],
          argb: 0,
          width: 4,
        ),
      ),
    );
  }
  for (var i = 0; i < tutorElements; i++) {
    s = s.apply(
      AddElement(
        TextElement(
          id: 't$i',
          origin: Origin.tutor,
          rect: BRect.fromXYWH(100.0 + i * 20, 100, 120, 40),
          text: 'x$i',
          size: 24,
          argb: BoardColor.ink.code,
        ),
      ),
    );
  }
  return s;
}

void main() {
  final errors = <AppError>[
    Timeout(),
    ServerError(),
    RateLimited(),
    NetworkUnavailable(),
    ModelUnavailable(),
    InsufficientCredits(requiredMicro: 9, availableMicro: 1),
    DailyCapReached(resetAt: DateTime.utc(2026, 1, 2)),
    PayloadTooLarge(),
    Unknown(),
  ];

  // Feature: dwino-ai-platform, Property 43: Failed Tutor request preserves the board
  property('Feature: dwino-ai-platform, Property 43: any request failure leaves the board as it was, and a retry sends the same stored turn', () {
    forAll(combine3(constantFrom(errors), integer(min: 0, max: 6), integer(min: 0, max: 6)), (v) async {
      final (error, strokes, tutor) = v;
      final events = FakeEventRepository();
      final board = FakeBoard()..state = _board(strokes, tutor);
      final before = board.state;
      final voice = FakeVoice();
      final outcomes = StreamController<TurnOutcome>.broadcast();
      final bundles = <FakeCalls>[
        FakeCalls([TutorFailed(error)]),
      ];
      final writer = SessionEventWriter(
        events: events,
        sessionId: 's1',
        ownerId: 'u1',
        deviceId: 'd1',
        sinceStart: () => Duration.zero,
      );
      final controller = TutorSessionController(
        sessionId: 's1',
        workspaceId: 'p-u1',
        ownerId: 'u1',
        personal: true,
        locale: () => 'en',
        openCalls: () => bundles.last,
        events: events,
        writer: writer,
        sessions: FakeSessionRepository(),
        memory: FakeMemory(),
        engine: PlaybackEngine(board: board, speech: FakeSpeech()),
        outcomes: outcomes.stream,
        signals: voice.signals,
        studentInk: const Stream.empty(),
        voice: voice,
        startedAt: DateTime.utc(2026),
        transcriptWait: Duration.zero,
      );
      await controller.start();
      final video = Uint8List(4); // what `readyTurn` carries
      // The turn is persisted by the pipeline before anything is sent.
      await writer.append([
        [const EventPayload.studentTurn(durationMs: 2000), EventPayload.turnVideo(part: 0, parts: 1, video: video)],
      ]).issued;
      outcomes.add(readyTurn(1));
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(Duration.zero);
      }

      // The failure did not touch the board or store a reply, and the turn can be sent again.
      expect(board.state.elements, before.elements);
      expect(board.state.registry.keys.toList(), before.registry.keys.toList());
      expect(board.events, isEmpty);
      expect(events.sorted.map((e) => e.payload).whereType<TutorReplyPayload>(), isEmpty);
      expect(controller.state.value.phase, TutorPhase.failed);
      expect(controller.state.value.canRetry, isTrue);
      expect(controller.pendingTurnSeq, 1);
      expect(bundles.single.closed, isTrue, reason: 'a failed turn settles nothing but still closes its bundle');

      // The retry carries the same stored turn: the same video as the newest user turn.
      bundles.add(
        FakeCalls([
          fakeReply([const TextPart('Here again.')]),
        ]),
      );
      await controller.retryTurn();
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      Uint8List? sentVideo(FakeCalls c) =>
          c.prompts.single.turns.last.parts.whereType<VideoPart>().map((p) => p.bytes).firstOrNull;
      expect(sentVideo(bundles.last), video);
      expect(controller.state.value.phase, TutorPhase.idle);
      await controller.dispose();
      await outcomes.close();
    });
  });
}
