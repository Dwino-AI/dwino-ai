// ignore_for_file: prefer_initializing_formals
// Runs Session_Processing jobs on this device (Requirement 55, design "Session processing"): one job at a time, in
// the order of the requests, with the stages preparing, summarizing and indexing. Plain Dart with injected
// dependencies, so it is tested without Firebase; `session_processing_providers.dart` wires the real ones.
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/summary_prompt.dart';

/// Everything a job needs from the outside.
class ProcessingEnv {
  /// The signed-in user, or null.
  final String? Function() uid;
  final bool Function() introSeen;
  final Future<void> Function() markIntroSeen;
  final Future<TutorSession?> Function(String sessionId) loadSession;
  final Future<SessionSummary?> Function(String sessionId) loadSummary;
  final Future<List<SessionEvent>> Function(String sessionId, int afterSeq) conversationEvents;

  /// The newest Student_Turns of a session, to see pending transcripts resolve.
  final Future<List<SessionEvent>> Function(String sessionId) recentStudentTurns;
  final Future<InferenceResult> Function(InferenceJob job, HybridCancelToken cancel) infer;

  /// Stores the summary and sets `hasSummary` in one batch. The service does not wait for its acknowledgement.
  final Future<void> Function(SessionSummary summary, {required bool replace}) storeSummary;
  final Future<void> Function(IndexDocument doc) indexDocument;
  final DateTime Function() now;
  final Future<void> Function(Duration) delay;
  final void Function(String code, {Object? error, StackTrace? stack, String? detail}) log;
  const ProcessingEnv({
    required this.uid,
    required this.introSeen,
    required this.markIntroSeen,
    required this.loadSession,
    required this.loadSummary,
    required this.conversationEvents,
    required this.recentStudentTurns,
    required this.infer,
    required this.storeSummary,
    required this.indexDocument,
    required this.now,
    required this.delay,
    required this.log,
  });
}

/// What the UI reads: the running job first, the waiting ones, the last failure and whether the first-time dialog is
/// due.
class ProcessingSnapshot {
  final List<ProcessingJob> jobs;
  final ProcessingFailureNotice? failure;
  final ProcessingCompletionNotice? completion;
  final bool awaitingIntro;
  const ProcessingSnapshot({this.jobs = const [], this.failure, this.completion, this.awaitingIntro = false});

  static const ProcessingSnapshot empty = ProcessingSnapshot();

  ProcessingJob? get current => jobs.isEmpty ? null : jobs.first;
  int get waitingCount => jobs.isEmpty ? 0 : jobs.length - 1;
  bool hasJob(String sessionId) => jobs.any((j) => j.sessionId == sessionId);
  bool get isIdle => jobs.isEmpty && failure == null && completion == null;
}

class SessionProcessingService {
  final ProcessingEnv _env;
  final void Function(ProcessingSnapshot) _onChanged;
  final ProcessingQueue _queue = ProcessingQueue();
  HybridCancelToken? _token;
  bool _runnerBusy = false;
  bool _awaitingIntro = false;
  bool _disposed = false;

  SessionProcessingService(this._env, {required void Function(ProcessingSnapshot) onChanged}) : _onChanged = onChanged;

  ProcessingSnapshot get snapshot => ProcessingSnapshot(
    jobs: _queue.jobs,
    failure: _queue.failure,
    completion: _queue.completion,
    awaitingIntro: _awaitingIntro,
  );

  void _emit() {
    if (!_disposed) _onChanged(snapshot);
  }

  /// Adds a job for [sessionId]. False when the session already has one. [manual] is a Process or Retry action.
  bool request({required String sessionId, required String workspaceId, required String title, bool manual = false}) {
    if (_disposed || _env.uid() == null) return false;
    final added = _queue.enqueue(
      ProcessingJob(sessionId: sessionId, workspaceId: workspaceId, title: title, manual: manual),
    );
    _emit();
    if (added) unawaited(_pump());
    return added;
  }

  /// The Student dismissed the first-time dialog: remember it and start.
  Future<void> acknowledgeIntro() async {
    if (!_awaitingIntro) return;
    _awaitingIntro = false;
    try {
      await _env.markIntroSeen();
    } catch (error, stack) {
      _env.log('introFlagFailed', error: error, stack: stack);
    }
    _emit();
    unawaited(_pump());
  }

  /// Retries the failed job.
  void retry() {
    final f = _queue.failure;
    if (f == null) return;
    request(sessionId: f.job.sessionId, workspaceId: f.job.workspaceId, title: f.job.title, manual: true);
  }

  void dismissFailure() {
    _queue.dismissFailure();
    _emit();
  }

  void dismissCompletion() {
    _queue.dismissCompletion();
    _emit();
  }

  /// Stops the job of [sessionId] at once, whether it runs or waits (Requirement 55.8, 55.10).
  void cancel(String sessionId) {
    _queue.forget(sessionId);
    final running = _queue.running;
    if (running != null && running.sessionId == sessionId) {
      _token?.cancel();
      _queue.finish(sessionId, const ProcessingCancelled());
    }
    _emit();
  }

  /// Cancels everything and forgets the failure (sign-out, account deletion).
  void cancelAll() {
    _token?.cancel();
    _queue.clear();
    _awaitingIntro = false;
    _emit();
  }

  void dispose() {
    _disposed = true;
    _token?.cancel();
    _queue.clear();
  }

  Future<void> _pump() async {
    if (_disposed || _runnerBusy || _queue.running != null || _queue.waiting.isEmpty) return;
    if (!_env.introSeen()) {
      if (!_awaitingIntro) {
        _awaitingIntro = true;
        _emit();
      }
      return;
    }
    final job = _queue.startNext();
    if (job == null) return;
    _runnerBusy = true;
    final token = _token = HybridCancelToken();
    _emit();
    ProcessingOutcome outcome;
    try {
      outcome = await _execute(job, token);
    } on Object catch (error, stack) {
      _env.log('unexpected', error: error, stack: stack, detail: job.sessionId);
      outcome = ProcessingFailed(ProcessingFailure.modelFailed, detail: '$error');
    }
    _runnerBusy = false;
    if (token.isCancelled) {
      // The job was cancelled while it ran: [cancel] already removed it and nothing was stored after that.
      outcome = const ProcessingCancelled();
      if (_queue.running?.sessionId == job.sessionId) _queue.finish(job.sessionId, outcome);
    } else {
      final silent = outcome is ProcessingFailed && outcome.reason == ProcessingFailure.nothingToProcess && !job.manual;
      _queue.finish(job.sessionId, silent ? const ProcessingCancelled() : outcome);
    }
    _emit();
    unawaited(_pump());
  }

  void _stage(ProcessingJob job, ProcessingStage stage) {
    _queue.advance(job.sessionId, stage);
    _emit();
  }

  Future<ProcessingOutcome> _execute(ProcessingJob job, HybridCancelToken token) async {
    final uid = _env.uid();
    if (uid == null) return const ProcessingCancelled();
    final id = job.sessionId;

    // ---- preparing
    final session = await _env.loadSession(id);
    if (token.isCancelled) return const ProcessingCancelled();
    if (session == null) return const ProcessingFailed(ProcessingFailure.storageFailed, detail: 'session not found');
    final previous = session.hasSummary ? await _env.loadSummary(id) : null;
    final afterSeq = previous?.sourceSeq ?? 0;
    final update = previous != null && previous.sourceSeq != null;
    var events = await _env.conversationEvents(id, update ? afterSeq : 0);
    events = await _waitForTranscripts(id, events, token);
    if (token.isCancelled) return const ProcessingCancelled();
    if (!hasProcessableEvents(events) && !update) return const ProcessingFailed(ProcessingFailure.nothingToProcess);

    // ---- summarizing
    _stage(job, ProcessingStage.summarizing);
    final transcript = transcriptOf(session.observation, events, afterSeq: update ? afterSeq : 0);
    ParsedSessionSummary? parsed;
    var lastSeq = update ? (transcript.lastSeq > afterSeq ? transcript.lastSeq : afterSeq) : transcript.lastSeq;
    if (update && transcript.isEmpty) {
      // Nothing new since the stored summary: keep it and only make sure it is indexed.
      parsed = ParsedSessionSummary(previous.text, previous.highlights);
      lastSeq = afterSeq;
    } else {
      if (transcript.isEmpty) return const ProcessingFailed(ProcessingFailure.nothingToProcess);
      final material = needsReduction(transcript, previousSummary: previous?.text ?? '')
          ? await _reduce(job, uid, transcript, token)
          : transcript;
      if (material is ProcessingOutcome) return material;
      final condensed = material as SessionTranscript;
      final prompt = update
          ? buildSessionSummaryUpdatePrompt(
              previousSummary: previous.text,
              previousHighlights: previous.highlights,
              newMaterial: condensed,
            )
          : buildSessionSummaryPrompt(condensed);
      final result = await _ask(job, uid, prompt, token);
      if (result is ProcessingOutcome) return result;
      parsed = result as ParsedSessionSummary;
      lastSeq = transcript.lastSeq;
    }
    if (token.isCancelled) return const ProcessingCancelled();
    final now = _env.now();
    final summary = SessionSummary(
      id: id,
      ownerId: uid,
      workspaceId: session.workspaceId,
      text: parsed.text,
      highlights: parsed.highlights,
      sourceSeq: lastSeq,
      createdBy: previous?.createdBy ?? uid,
      createdAt: previous?.createdAt ?? now,
      updatedAt: now,
    );
    if (!(update && transcript.isEmpty)) {
      // The batch is not awaited: an offline device only gets the acknowledgement later (Requirement 34).
      unawaited(
        _env.storeSummary(summary, replace: previous != null).catchError((Object error, StackTrace stack) {
          _env.log('storeFailed', error: error, stack: stack, detail: id);
        }),
      );
    }

    // ---- indexing (the summary is stored; a failure here leaves the session processed and the sync finishes it)
    if (token.isCancelled) return _processed(id);
    _stage(job, ProcessingStage.indexing);
    try {
      final observation = session.observation.trim();
      if (observation.isNotEmpty) {
        await _env.indexDocument(
          IndexDocument(
            docId: 'sessions/$id',
            kind: IndexKind.observation,
            workspaceId: session.workspaceId,
            ownerId: uid,
            date: session.updatedAt ?? now,
            updatedAt: session.updatedAt ?? now,
            text: observation,
          ),
        );
      }
      if (token.isCancelled) return _processed(id);
      await _env.indexDocument(
        IndexDocument(
          docId: 'sessionSummaries/$id',
          kind: IndexKind.summary,
          workspaceId: session.workspaceId,
          ownerId: uid,
          date: summary.createdAt ?? now,
          updatedAt: now,
          text: [summary.text, ...summary.highlights].where((t) => t.trim().isNotEmpty).join('\n'),
        ),
      );
    } on Object catch (error, stack) {
      _env.log('indexFailed', error: error, stack: stack, detail: id);
    }
    return _processed(id);
  }

  /// The outcome of a job that stored its summary, with the variant and Cloud model name of its last answer.
  ProcessingProcessed _processed(String sessionId) {
    final r = _queue.running;
    final job = r != null && r.sessionId == sessionId ? r : null;
    return ProcessingProcessed(produced: job?.produced, cloudModelName: job?.cloudModelName);
  }

  /// Waits up to [kTranscriptWait] for Student_Turns whose transcript is still pending, polling with a growing pause,
  /// then goes on with the transcripts that exist (Requirement 55.2).
  Future<List<SessionEvent>> _waitForTranscripts(String id, List<SessionEvent> events, HybridCancelToken token) async {
    var current = events;
    var waited = Duration.zero;
    var pause = const Duration(seconds: 1);
    while (pendingTranscriptSeqs(current).isNotEmpty && waited < kTranscriptWait && !token.isCancelled) {
      final step = pause + waited > kTranscriptWait ? kTranscriptWait - waited : pause;
      await _env.delay(step);
      waited += step;
      pause *= 2;
      final fresh = {for (final e in await _env.recentStudentTurns(id)) e.seq: e};
      current = [for (final e in current) fresh[e.seq] ?? e];
    }
    return current;
  }

  /// The first pass of the reduction: the summary of each part of a long session, as lines of a smaller transcript.
  /// Returns a [SessionTranscript], or an outcome when a call failed or the job was cancelled.
  Future<Object> _reduce(ProcessingJob job, String uid, SessionTranscript t, HybridCancelToken token) async {
    final parts = splitForReduction([for (final l in t.lines) l.render()]);
    final lines = <TranscriptLine>[];
    for (var i = 0; i < parts.length; i++) {
      if (token.isCancelled) return const ProcessingCancelled();
      final result = await _ask(job, uid, buildPartSummaryPrompt(parts[i], index: i + 1, total: parts.length), token);
      if (result is ProcessingOutcome) return result;
      lines.add(TranscriptLine(t.lastSeq, Speaker.part, (result as ParsedSessionSummary).text));
    }
    return SessionTranscript(observation: t.observation, lines: lines, lastSeq: t.lastSeq);
  }

  /// One model call. Returns the parsed summary, or the outcome that ends the job.
  Future<Object> _ask(ProcessingJob job, String uid, String prompt, HybridCancelToken token) async {
    final result = await _env.infer(
      InferenceJob(
        task: InferenceTask.summary,
        prompt: prompt,
        systemInstruction: kProcessingSystemInstruction,
        responseSchema: kSessionSummarySchema,
        workspaceId: job.workspaceId,
        actorId: uid,
        sessionId: job.sessionId,
        accept: (text) => parseSessionSummary(text) != null,
      ),
      token,
    );
    if (token.isCancelled) return const ProcessingCancelled();
    switch (result) {
      case InferenceDeclined():
        return const ProcessingFailed(ProcessingFailure.insufficientCredits, detail: 'cost declined');
      case InferenceFailed(:final error):
        return ProcessingFailed(_reasonOf(error), detail: error.detail ?? error.code);
      case InferenceDone(:final text, :final producedBy, :final modelId):
        final variant = producedVariant(producedBy);
        if (variant != null) {
          _queue.setProduced(job.sessionId, variant, cloudModelName: modelId);
          _emit();
        }
        final parsed = parseSessionSummary(text);
        return parsed ?? const ProcessingFailed(ProcessingFailure.modelFailed, detail: 'unreadable answer');
    }
  }

  static ProcessingFailure _reasonOf(AppError e) => switch (e) {
    NetworkUnavailable() => ProcessingFailure.offline,
    InsufficientCredits() || DailyCapReached() || LimitExceeded() => ProcessingFailure.insufficientCredits,
    Timeout() => ProcessingFailure.timeout,
    _ => ProcessingFailure.modelFailed,
  };
}
