import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_service.dart';

SessionEvent studentEvent(int seq, {String? transcript, TranscriptStatus status = TranscriptStatus.done}) =>
    SessionEvent(
      id: '$seq',
      ownerId: 'u',
      deviceId: 'd',
      seq: seq,
      t: seq,
      payload: EventPayload.studentTurn(durationMs: 1, transcript: transcript, transcriptStatus: status),
    );

SessionEvent tutorEvent(int seq, String text) => SessionEvent(
  id: '$seq',
  ownerId: 'u',
  deviceId: 'd',
  seq: seq,
  t: seq,
  payload: EventPayload.tutorReply(
    items: [
      {'type': 'text', 'text': text},
    ],
  ),
);

const String kAnswer = '{"summary":"We practised fractions.","highlights":["halves"]}';

/// A model call that waits for the test to answer it.
class PendingCall {
  final InferenceJob job;
  final HybridCancelToken token;
  final Completer<InferenceResult> _c = Completer();
  PendingCall(this.job, this.token);
  void answer([String text = kAnswer]) => _c.complete(InferenceDone(text: text, producedBy: ProducedBy.onDevice));
  void fail(InferenceResult result) => _c.complete(result);
}

/// The injected world of one [SessionProcessingService].
class ProcessingHarness {
  String? uid = 'u1';
  bool introSeen = true;
  bool introMarked = false;
  final Map<String, TutorSession> sessions = {};
  final Map<String, SessionSummary> summaries = {};
  final Map<String, List<SessionEvent>> events = {};

  /// The sequence numbers each transcription request was asked for.
  final List<List<int>> transcribeRequests = [];
  Object? transcribeError;
  final List<(SessionSummary, bool)> stored = [];
  final List<IndexDocument> indexed = [];
  final List<Duration> delays = [];
  final List<String> logs = [];
  final List<PendingCall> calls = [];
  Object? indexError;

  /// When set, model calls complete at once with this text instead of waiting.
  String? autoAnswer;
  InferenceResult Function(InferenceJob)? autoResult;
  int inFlight = 0;
  int maxInFlight = 0;
  final List<ProcessingSnapshot> snapshots = [];
  late final SessionProcessingService service;

  ProcessingHarness() {
    service = SessionProcessingService(
      ProcessingEnv(
        uid: () => uid,
        introSeen: () => introSeen,
        markIntroSeen: () async => introMarked = introSeen = true,
        loadSession: (id) async => sessions[id],
        loadSummary: (id) async => summaries[id],
        conversationEvents: (id, after) async => [
          for (final e in events[id] ?? const <SessionEvent>[])
            if (e.seq > after) e,
        ],
        transcribeTurns: (id, workspaceId, turns, cancel) async {
          transcribeRequests.add([for (final t in turns) t.seq]);
          if (transcribeError != null) throw transcribeError!;
          // The transcripts land on the stored events, which the service reads again.
          events[id] = [
            for (final e in events[id] ?? const <SessionEvent>[])
              if (e.payload is StudentTurnPayload && turns.any((t) => t.seq == e.seq))
                studentEvent(e.seq, transcript: 'said ${e.seq}')
              else
                e,
          ];
        },
        infer: (job, token) async {
          inFlight++;
          if (inFlight > maxInFlight) maxInFlight = inFlight;
          try {
            if (autoResult != null) return autoResult!(job);
            if (autoAnswer != null) return InferenceDone(text: autoAnswer!, producedBy: ProducedBy.onDevice);
            final call = PendingCall(job, token);
            calls.add(call);
            return await call._c.future;
          } finally {
            inFlight--;
          }
        },
        storeSummary: (s, {required replace}) async => stored.add((s, replace)),
        indexDocument: (d) async {
          if (indexError != null) throw indexError!;
          indexed.add(d);
        },
        now: () => DateTime.utc(2026, 1, 1),
        delay: (d) async => delays.add(d),
        log: (code, {error, stack, detail}) => logs.add(code),
      ),
      onChanged: snapshots.add,
    );
  }

  TutorSession addSession(
    String id, {
    String observation = '',
    bool hasSummary = false,
    List<SessionEvent>? withEvents,
  }) {
    final s = TutorSession(
      id: id,
      workspaceId: 'w1',
      ownerId: 'u1',
      title: 'Title $id',
      observation: observation,
      hasSummary: hasSummary,
    );
    sessions[id] = s;
    events[id] =
        withEvents ?? [studentEvent(1, transcript: 'What is a fraction?'), tutorEvent(2, 'A part of a whole.')];
    return s;
  }

  bool request(String id, {bool manual = false}) =>
      service.request(sessionId: id, workspaceId: 'w1', title: 'Title $id', manual: manual);

  ProcessingSnapshot get now => service.snapshot;

  /// Lets queued microtasks and the zero-delay futures run.
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}
