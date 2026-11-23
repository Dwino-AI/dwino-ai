// Integration tests of the Tutor loop with recorded model replies (Requirements 11, 24, 34, 52). Everything between the
// model endpoint and the board is real: the AI gateway, the client credit service on a Firestore fake, the Tutor
// client, the session controller, the playback engine and the board state. Only the model, the speaker and the
// network are scripted.
import 'dart:async';


import 'package:flutter/foundation.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/credits/client_credit_service.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';
import 'package:dwino_ai/features/tutor/session/tutor_turn_calls.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

import '../helpers/config_fixtures.dart';
import '../helpers/fake_event_repository.dart';
import '../helpers/fake_session_repository.dart';
import '../helpers/playback_fakes.dart';
import '../helpers/tutor_session_fakes.dart';

/// The model as a script of recorded answers. Each call takes the next one.
class RecordedModel implements ModelEndpoint {
  final List<List<PromptPart>> replies = [];

  /// Calls of the Tutor role. The background transcription of each turn is a second call of the same bundle; it gets
  /// a fixed transcript and does not use up a recorded reply.
  int calls = 0;
  int transcriptions = 0;

  @override
  Future<ModelResponse> generate(ModelEntry entry, ModelRole role, AiRequest request) async {
    if (role == ModelRole.transcriptionLlm) {
      transcriptions++;
      return ModelResponse(
        text: '```transcript\nthe student said something\n```',
        modelId: entry.modelId,
        servedRole: role,
        usage: const ModelUsage(prompt: {Modality.text: 300}, candidates: {Modality.text: 30}),
      );
    }
    final parts = replies[calls++];
    return ModelResponse(
      text: parts.whereType<TextPart>().map((p) => p.text).join(),
      modelId: entry.modelId,
      servedRole: role,
      usage: const ModelUsage(prompt: {Modality.text: 1000}, candidates: {Modality.text: 200}),
      parts: parts,
    );
  }

  @override
  Stream<ModelChunk> generateStream(ModelEntry entry, ModelRole role, AiRequest request) => throw UnimplementedError();
}

class SwitchableCredits extends ClientCreditService {
  bool serverReachable = true;
  SwitchableCredits({required super.refs, required super.clock, required super.pending, required super.deviceNow})
    : super(
        confirmThresholdMicro: () => 1 << 40,
        backoff: const Backoff(base: Duration(milliseconds: 1), cap: Duration(milliseconds: 2), maxAttempts: 1 << 30),
        // The retry loop of a failed settlement waits on a real timer, so the test's own timers still run.
        sleep: (_) => Future<void>.delayed(const Duration(milliseconds: 2)),
      );

  @override
  Future<SettlementResult> settle(SettlementRequest request) {
    if (!serverReachable) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    return super.settle(request);
  }
}

FunctionCallPart _write(String id, {String? speech}) => FunctionCallPart('write_text', {
  'element_id': id,
  'x': 100,
  'y': 100,
  'text': 'x+1',
  'accompanying_speech': ?speech,
});

void main() {
  const ws = 'p-u1';
  final now = DateTime.utc(2026, 3, 10, 12);
  const startBalance = 10000000;

  late FakeFirebaseFirestore db;
  late SwitchableCredits credits;
  late RecordedModel model;
  late AiGateway gateway;
  late FakeEventRepository events;
  late FakeSessionRepository sessions;
  late FakeBoard board;
  late FakeSpeech speech;
  late FakeMemory memory;
  late FakeVoice voice;
  late PlaybackEngine engine;
  late StreamController<TurnOutcome> outcomes;
  late SessionEventWriter writer;
  late TutorSessionController controller;
  var online = true;

  Future<int> balance() async =>
      (await db.doc('workspaces/$ws/balance/current').get()).data()!['availableMicro'] as int;
  Future<List<String>> ledger() async =>
      (await db.collection('workspaces/$ws/ledger').get()).docs.map((d) => d.id).toList();

  Future<void> settle() async {
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  TutorSessionController newController({Stream<TurnOutcome>? turns}) => TutorSessionController(
    sessionId: 's1',
    workspaceId: ws,
    ownerId: 'u1',
    personal: true,
    locale: () => 'en',
    openCalls: () => BundleTutorCalls(
      TutorClient(workspaceId: ws, actorId: 'u1', sessionId: 's1', sleep: (_) async {}),
      gateway.openBundle(workspaceId: ws, actorId: 'u1', sessionId: 's1'),
    ),
    events: events,
    writer: writer,
    sessions: sessions,
    memory: memory,
    engine: engine,
    outcomes: turns ?? outcomes.stream,
    signals: voice.signals,
    studentInk: const Stream.empty(),
    voice: voice,
    startedAt: DateTime.utc(2026),
    observation: '',
    transcriptWait: Duration.zero,
  );

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.doc('workspaces/$ws/balance/current').set({
      'availableMicro': startBalance,
      'lastEntryId': '',
      'schemaVersion': 1,
    });
    await db.doc('config/credits').set({'maxEntryMicro': 2500000, 'dailyRequests': 100, 'dailySpendMicro': 50000000});
    credits = SwitchableCredits(
      refs: FirestoreRefs(db),
      clock: ServerClock(deviceNow: () => now),
      pending: MemoryPendingCallStore(),
      deviceNow: () => now,
    );
    model = RecordedModel();
    online = true;
    gateway = AiGateway(
      cloud: CloudClient(
        endpoint: model,
        models: () => defaultSettings.models,
        pricing: () => defaultSettings.pricing,
        rateLimitBackoff: const Backoff(
          base: Duration(milliseconds: 1),
          cap: Duration(milliseconds: 2),
          maxAttempts: 3,
        ),
        sleep: (_) async {},
      ),
      credits: credits,
      markers: credits,
      pricing: () => defaultSettings.pricing,
      creditsConfig: () => defaultSettings.credits,
      flag: (f) => f != Flag.maintenance,
      online: () => online,
      now: () => now,
    );
    events = FakeEventRepository();
    sessions = FakeSessionRepository()..seed('s1');
    board = FakeBoard();
    speech = FakeSpeech();
    memory = FakeMemory();
    voice = FakeVoice();
    engine = PlaybackEngine(board: board, speech: speech);
    outcomes = StreamController<TurnOutcome>.broadcast();
    writer = SessionEventWriter(
      events: events,
      sessionId: 's1',
      ownerId: 'u1',
      deviceId: 'd1',
      sinceStart: () => Duration.zero,
    );
    controller = newController();
    await controller.start();
  });
  tearDown(() async => controller.dispose());

  Iterable<EventPayload> stored() => events.sorted.map((e) => e.payload);

  test(
    'recorded replies run through the gateway, the board and the ledger: draw, skip the invalid, ignore, edit',
    () async {
      model.replies.addAll([
        // 1: a spoken line, a valid drawing and an edit of an element the Tutor never made.
        [
          const TextPart('Look at this.'),
          _write('a', speech: 'Here.'),
          FunctionCallPart('edit_element', {'element_id': 'never-created', 'text': 'x'}),
        ],
        // 2: the Tutor stays silent.
        [const TextPart(kIgnoreTurnSentinel)],
        // 3: a note about the Student.
        [
          FunctionCallPart('update_session_observation', {
            'edits': [
              {'old_text': '', 'new_text': 'Weak at fractions.'},
            ],
          }),
          const TextPart('Noted.'),
        ],
      ]);

      outcomes.add(readyTurn(1));
      await settle();
      expect(board.state.registry.keys, ['a'], reason: 'only the valid drawing was applied');
      expect(speech.spoken, [
        ['Look at this.'],
        ['Here.'],
      ]);
      final first = stored().whereType<TutorReplyPayload>().single;
      expect(first.items.map((i) => i['type']), ['text', 'call', 'call']);
      expect(await ledger(), hasLength(1), reason: 'one metered debit for the whole turn');
      expect(await balance(), lessThan(startBalance));
      final afterFirst = await balance();

      outcomes.add(readyTurn(2));
      await settle();
      expect(stored().whereType<TutorReplyPayload>().last.responseKind, 'ignore');
      expect(speech.spoken, hasLength(2), reason: 'an ignored turn is not spoken');
      expect(board.state.registry.keys, ['a']);
      expect(await ledger(), hasLength(2), reason: 'the call was made, so it is paid');
      expect(await balance(), lessThan(afterFirst));

      outcomes.add(readyTurn(3));
      await settle();
      final noted = stored().whereType<TutorReplyPayload>().last.items.firstWhere((i) => i['type'] == 'call');
      expect((noted['response'] as Map)['ok'], isTrue, reason: 'the observation edit was applied');
      expect(speech.spoken.last, ['Noted.']);
      expect(await ledger(), hasLength(3));
      expect(model.calls, 3);
    },
  );

  test(
    'offline the turn fails without a charge or a board change, and after reconnecting the retry sends it again',
    () async {
      model.replies.add([const TextPart('Welcome back.'), _write('b')]);
      online = false;
      outcomes.add(readyTurn(1));
      await settle();
      expect(controller.state.value.phase, TutorPhase.failed);
      expect(controller.state.value.canRetry, isTrue);
      expect(board.state.registry, isEmpty);
      expect(model.calls, 0);
      expect(await ledger(), isEmpty);
      expect(await balance(), startBalance);

      online = true;
      await controller.retryTurn();
      await settle();
      expect(controller.state.value.phase, TutorPhase.idle);
      expect(board.state.registry.keys, ['b']);
      expect(speech.spoken, [
        ['Welcome back.'],
      ]);
      expect(await ledger(), hasLength(1));
      expect(model.calls, 1);
    },
  );

  test(
    'a settlement that cannot reach the server is kept, the reply still plays, and it is charged after reconnecting',
    () async {
      model.replies.add([const TextPart('Here is the idea.')]);
      credits.serverReachable = false;
      outcomes.add(readyTurn(1));
      await settle();
      expect(speech.spoken, [
        ['Here is the idea.'],
      ], reason: 'delivery never waits for settlement');
      expect(await ledger(), isEmpty);
      expect(await balance(), startBalance);

      credits.serverReachable = true;
      await credits.drain();
      expect(await ledger(), hasLength(1));
      expect(await balance(), lessThan(startBalance));
      await credits.drain();
      expect(await ledger(), hasLength(1), reason: 'a second drain never charges twice');
    },
  );

  test(
    'after a relaunch a stored turn without a reply is offered again and the retry is answered and charged once',
    () async {
      // The first run stored the Student's turn and was killed before the reply.
      await writer.append([
        [
          const EventPayload.studentTurn(durationMs: 1000),
          EventPayload.turnVideo(part: 0, parts: 1, video: Uint8List(2)),
        ],
      ]).issued;
      await controller.dispose();

      model.replies.add([const TextPart('Sorry for the wait.')]);
      controller = newController(turns: const Stream.empty());
      await controller.start();
      expect(controller.pendingTurnSeq, 1);
      expect(controller.state.value.canRetry, isTrue);
      expect(model.calls, 0, reason: 'nothing is sent without the Student asking');

      await controller.retryTurn();
      await settle();
      expect(speech.spoken, [
        ['Sorry for the wait.'],
      ]);
      expect(controller.pendingTurnSeq, isNull);
      expect(stored().whereType<TutorReplyPayload>(), hasLength(1));
      // The Tutor reply is charged once. The turn that never had a transcript is transcribed when the session
      // reopens, which is a call of its own and its own entry (Requirement 25.2, 25.6).
      final reasons = [for (final d in (await db.collection('workspaces/$ws/ledger').get()).docs) d.data()['reason']];
      expect(reasons..sort(), ['transcription', 'tutor_turn']);
      expect(model.calls, 1);
      expect(model.transcriptions, 1);
      // A third start finds the reply and offers nothing.
      await controller.dispose();
      controller = newController(turns: const Stream.empty());
      await controller.start();
      expect(controller.pendingTurnSeq, isNull);
      expect(controller.state.value.canRetry, isFalse);
    },
  );
}
