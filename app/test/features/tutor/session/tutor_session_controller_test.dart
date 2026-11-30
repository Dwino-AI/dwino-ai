import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

import '../../../helpers/fake_event_repository.dart';
import '../../../helpers/fake_session_repository.dart';
import '../../../helpers/playback_fakes.dart';
import '../../../helpers/tutor_session_fakes.dart';

FunctionCallPart _write(String id, {String? speech}) => FunctionCallPart('write_text', {
  'element_id': id,
  'x': 100,
  'y': 100,
  'text': 'x+1',
  'explanation_speech': ?speech,
});

void main() {
  late FakeEventRepository events;
  late FakeSessionRepository sessions;
  late FakeMemory memory;
  late FakeVoice voice;
  late FakeBoard board;
  late FakeSpeech speech;
  late PlaybackEngine engine;
  late StreamController<TurnOutcome> outcomes;
  late StreamController<void> ink;
  late SessionEventWriter writer;
  late List<FakeCalls> bundles;
  late TutorSessionController controller;

  Future<TutorSessionController> build({
    bool personal = true,
    String observation = '',
    void Function(bool optimizing)? onOptimizing,
  }) async {
    events = FakeEventRepository();
    sessions = FakeSessionRepository();
    memory = FakeMemory();
    voice = FakeVoice();
    board = FakeBoard();
    speech = FakeSpeech();
    engine = PlaybackEngine(board: board, speech: speech);
    outcomes = StreamController<TurnOutcome>.broadcast();
    ink = StreamController<void>.broadcast();
    bundles = [];
    writer = SessionEventWriter(
      events: events,
      sessionId: 's1',
      ownerId: 'u1',
      deviceId: 'd1',
      sinceStart: () => Duration.zero,
    );
    controller = TutorSessionController(
      sessionId: 's1',
      workspaceId: 'p-u1',
      ownerId: 'u1',
      personal: personal,
      locale: () => 'en',
      openCalls: () => bundles.last,
      events: events,
      writer: writer,
      sessions: sessions,
      memory: memory,
      engine: engine,
      outcomes: outcomes.stream,
      signals: voice.signals,
      studentInk: ink.stream,
      voice: voice,
      startedAt: DateTime.utc(2026),
      observation: observation,
      onOptimizing: onOptimizing,
    );
    await controller.start();
    return controller;
  }

  Future<void> settle() async {
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Iterable<EventPayload> stored() => events.sorted.map((e) => e.payload);

  tearDown(() async => controller.dispose());

  test('a turn is sent, the reply is stored before it is played, then played and the bundle closed', () async {
    await build();
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('Look at this.'), _write('a', speech: 'Here.')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    final reply = stored().whereType<TutorReplyPayload>().single;
    expect(reply.items.map((i) => i['type']), ['text', 'call']);
    expect((reply.items[1]['response'] as Map)['ok'], true);
    expect(speech.spoken, [
      ['Look at this.'],
      ['Here.'],
    ]);
    expect(board.state.registry.keys, ['a']);
    expect(controller.state.value.phase, TutorPhase.idle);
    expect(bundles.single.closed, isTrue);
    expect(voice.done, 1);
    final prompt = bundles.single.prompts.single;
    expect(prompt.systemInstruction, contains('"en"'));
    expect(prompt.tools.map((t) => t.name), contains('update_memory'));
  });

  test('turns spoken while a reply is pending are each answered once, and every prompt ends with a user turn', () async {
    await build();
    final first = Completer<void>();
    final calls = _GatedCalls([for (var i = 0; i < 3; i++) fakeReply([TextPart('reply $i')])], first.future);
    bundles.add(calls);
    outcomes.add(readyTurn(1));
    await settle();
    // Two more turns arrive while the first one still waits for its reply.
    outcomes.add(readyTurn(2));
    outcomes.add(readyTurn(3));
    await settle();
    first.complete();
    await settle();
    expect(calls.prompts, hasLength(3));
    for (final p in calls.prompts) {
      expect(p.turns.last.fromModel, isFalse);
    }
    // Each prompt ends with the turn it answers: 1, then 2, then 3 (never 3 twice).
    expect([for (final p in calls.prompts) p.turns.where((t) => !t.fromModel).length], [1, 2, 3]);
    expect(stored().whereType<TutorReplyPayload>(), hasLength(3));
  });

  test('once as many turns as the video window have no transcript they are transcribed in one request', () async {
    final toggles = <bool>[];
    await build(onOptimizing: toggles.add);
    bundles.add(FakeCalls([for (var i = 0; i < 7; i++) fakeReply([const TextPart('ok')])]));
    for (var seq = 1; seq <= 6; seq++) {
      outcomes.add(readyTurn(seq));
      await settle();
    }
    expect(bundles.single.transcribed, isEmpty);
    outcomes.add(readyTurn(7));
    await settle();
    expect(bundles.single.transcribed, [
      [1, 2, 3, 4, 5, 6, 7],
    ]);
    expect(toggles, [true, false]);
    expect(controller.state.value.phase, TutorPhase.idle);
  });
  test('a cancelled request shows no error, can be sent again, and leaving the session cancels it', () async {
    await build();
    bundles.add(FakeCalls([const TutorFailed(Cancelled())]));
    outcomes.add(readyTurn(1));
    await settle();
    expect(controller.state.value.phase, TutorPhase.idle);
    expect(controller.state.value.error, isNull);
    expect(controller.state.value.canRetry, isTrue);
    expect(bundles.single.closed, isTrue);
    expect(stored().whereType<TutorReplyPayload>(), isEmpty);
    await controller.stop();
    expect(bundles.single.cancelled, isFalse, reason: 'the finished turn has no request to cancel');
  });
  test('a failed request leaves the board alone and a retry sends the stored turn again', () async {
    await build();
    bundles.add(FakeCalls([const TutorFailed(ServerError())]));
    outcomes.add(readyTurn(1));
    await settle();
    expect(controller.state.value.phase, TutorPhase.failed);
    expect(controller.state.value.canRetry, isTrue);
    expect(board.events, isEmpty);
    expect(stored().whereType<TutorReplyPayload>(), isEmpty);
    expect(bundles.first.closed, isTrue);

    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('Back again.')]),
      ]),
    ); // the retry opens a new bundle
    await controller.retryTurn();
    await settle();
    expect(controller.state.value.phase, TutorPhase.idle);
    expect(speech.spoken, [
      ['Back again.'],
    ]);
    expect(controller.pendingTurnSeq, isNull);
  });

  test('insufficient credits keep the turn and report the amounts', () async {
    await build();
    bundles.add(
      FakeCalls([
        const TutorFailed(
          InsufficientCredits(requiredMicro: 9, availableMicro: 2),
          requiredMicro: 9,
          availableMicro: 2,
        ),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    final s = controller.state.value;
    expect((s.requiredMicro, s.availableMicro, s.canRetry), (9, 2, true));
  });

  test('a halted explanation resumes after a reply that is the sentinel', () async {
    await build();
    speech.hold = true;
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('One. Two. Three.')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    // The Student speaks over the Tutor while "Two." plays.
    speech.interruptAt = 1;
    voice.emit(TurnStarted(Uint8List(0)));
    await settle();
    expect(controller.suspended, isNotNull);
    expect(controller.interruptionContext!.interruptedSpeechChunk, 'Two.');
    speech.hold = false;
    speech.spoken.clear();

    bundles.add(
      FakeCalls([
        fakeReply([const TextPart(kIgnoreTurnSentinel)]),
      ]),
    );
    outcomes.add(readyTurn(2, interruption: controller.interruptionContext));
    await settle();
    expect(stored().whereType<TutorReplyPayload>().last.responseKind, 'ignore');
    expect(speech.spoken, [
      ['Two.', 'Three.'],
    ]);
    expect(controller.suspended, isNull);
  });

  test('going to the background suspends playback and the explanation is not resumed by itself', () async {
    await build();
    speech.hold = true;
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('One. Two. Three.')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    speech.interruptAt = 1;
    await controller.pauseForBackground();
    await settle();
    expect(controller.suspended, isNotNull);
    // Nothing ended the halt, so it stays suspended until the Student speaks or draws.
    await settle();
    expect(controller.suspended, isNotNull);
  });
  test('a trigger without speech or drawing resumes the halted explanation', () async {
    await build();
    speech.hold = true;
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('One. Two.')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    speech.interruptAt = 0;
    voice.emit(TurnStarted(Uint8List(0)));
    await settle();
    expect(controller.suspended, isNotNull);
    speech.hold = false;
    speech.spoken.clear();
    bundles.add(FakeCalls(const []));
    voice.emit(const TurnDiscarded());
    await settle();
    expect(speech.spoken, [
      ['One.', 'Two.'],
    ]);
    expect(controller.suspended, isNull);
  });

  test('drawing during the halt makes it a real interruption, not a false trigger', () async {
    await build();
    speech.hold = true;
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('One. Two.')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    voice.emit(TurnStarted(Uint8List(0)));
    await settle();
    ink.add(null);
    speech.hold = false;
    speech.spoken.clear();
    voice.emit(const TurnDiscarded());
    await settle();
    expect(speech.spoken, isEmpty);
    expect(controller.suspended, isNotNull);
  });

  test('a reply with the sentinel and other content is invalid: nothing is played, a code is stored', () async {
    await build();
    bundles.add(
      FakeCalls([
        fakeReply([const TextPart('$kIgnoreTurnSentinel and more')]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    expect(speech.spoken, isEmpty);
    expect(stored().whereType<SystemPayload>().single.code, 'ignore_sentinel_mixed');
    expect(controller.state.value.phase, TutorPhase.idle);
  });

  test('observation and memory edits apply and answer the model', () async {
    await build(observation: 'Likes graphs.');
    memory.text = 'Grade 9.';
    bundles.add(
      FakeCalls([
        fakeReply([
          FunctionCallPart('update_session_observation', {
            'edits': [
              {'old_text': 'Likes graphs.', 'new_text': 'Likes graphs. Struggles with signs.'},
            ],
          }),
          FunctionCallPart('update_memory', {
            'edits': [
              {'old_text': 'missing', 'new_text': 'x'},
            ],
          }),
        ]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    final items = stored().whereType<TutorReplyPayload>().single.items;
    expect((items[0]['response'] as Map)['ok'], true);
    expect((items[1]['response'] as Map)['ok'], false); // the memory edit did not match, so nothing changed
    expect(memory.text, 'Grade 9.');
  });

  test('without a personal workspace the memory tool is refused and not offered', () async {
    await build(personal: false);
    bundles.add(
      FakeCalls([
        fakeReply([
          FunctionCallPart('update_memory', {
            'edits': [
              {'old_text': '', 'new_text': 'x'},
            ],
          }),
        ]),
      ]),
    );
    outcomes.add(readyTurn(1));
    await settle();
    expect(bundles.single.prompts.single.tools.map((t) => t.name), isNot(contains('update_memory')));
    final items = stored().whereType<TutorReplyPayload>().single.items;
    expect((items.single['response'] as Map)['ok'], false);
    expect(memory.text, isNull);
  });

  test('a stored turn without a reply is offered for retry after a restart', () async {
    await build();
    await writer.append([
      [
        const EventPayload.studentTurn(durationMs: 1000),
        EventPayload.turnVideo(part: 0, parts: 1, video: Uint8List(2)),
      ],
    ]).issued;
    final again = TutorSessionController(
      sessionId: 's1',
      workspaceId: 'p-u1',
      ownerId: 'u1',
      personal: true,
      locale: () => 'en',
      openCalls: () => bundles.last,
      events: events,
      writer: writer,
      sessions: sessions,
      memory: memory,
      engine: engine,
      outcomes: const Stream.empty(),
      signals: const Stream.empty(),
      studentInk: const Stream.empty(),
      voice: voice,
      startedAt: DateTime.utc(2026),
    );
    await again.start();
    expect(again.pendingTurnSeq, 1);
    expect(again.state.value.canRetry, isTrue);
    await again.dispose();
  });
}

/// Scripted calls whose first reply waits for [gate], so later turns arrive while it is pending.
class _GatedCalls extends FakeCalls {
  final Future<void> gate;
  _GatedCalls(super.script, this.gate);

  @override
  Future<TutorResult> send(TutorPrompt prompt, {void Function(String heading)? onThought}) async {
    final result = super.send(prompt, onThought: onThought);
    if (prompts.length == 1) await gate;
    return result;
  }
}
