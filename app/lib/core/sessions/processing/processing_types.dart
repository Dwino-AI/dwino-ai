// The states, stages and job queue of Session_Processing (Requirement 55, design "Session processing"). Pure Dart.
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';

/// What the session list shows for a session (Requirement 55.11).
enum ProcessingState { unprocessed, processing, processed }

/// The persisted flag `hasSummary` is `processed`; a job of this device makes it `processing`, also while a changed
/// session is processed again (Requirement 55.13).
ProcessingState processingStateOf({required bool hasSummary, required bool hasJob}) =>
    hasJob ? ProcessingState.processing : (hasSummary ? ProcessingState.processed : ProcessingState.unprocessed);

/// The stages of a job, in order (Requirement 55.2).
enum ProcessingStage { preparing, summarizing, indexing }

/// Why a job ended without a result (Requirement 55.9). The session stays as it was.
enum ProcessingFailure { offline, insufficientCredits, modelFailed, timeout, storageFailed, nothingToProcess }

/// How a job ended.
sealed class ProcessingOutcome {
  const ProcessingOutcome();
}

/// The summary is stored and the session is `processed`.
final class ProcessingProcessed extends ProcessingOutcome {
  const ProcessingProcessed();
}

final class ProcessingCancelled extends ProcessingOutcome {
  const ProcessingCancelled();
}

final class ProcessingFailed extends ProcessingOutcome {
  final ProcessingFailure reason;

  /// Developer-facing detail for the log.
  final String? detail;
  const ProcessingFailed(this.reason, {this.detail});
}

/// Whether a closed session is processed on its own (Requirement 55.1). Nothing else starts a job by itself.
///
/// [processable]: the session has at least one Student_Turn or Tutor reply. [eventsWritten]: events were written while
/// the screen was open.
bool shouldProcessOnClose({
  required bool autoProcess,
  required bool processable,
  required bool hasSummary,
  required bool eventsWritten,
}) => autoProcess && processable && (!hasSummary || eventsWritten);

/// True when [events] hold at least one Student_Turn or Tutor reply, which is what Session_Processing summarizes.
bool hasProcessableEvents(Iterable<SessionEvent> events) =>
    events.any((e) => e.payload is StudentTurnPayload || e.payload is TutorReplyPayload);

/// The sequence numbers of Student_Turns whose transcript is still being made (Requirement 55.2).
List<int> pendingTranscriptSeqs(Iterable<SessionEvent> events) => [
  for (final e in events)
    if (e.payload case StudentTurnPayload(:final transcriptStatus) when transcriptStatus == TranscriptStatus.pending)
      e.seq,
];

/// One session waiting for or in a job.
class ProcessingJob {
  final String sessionId;
  final String workspaceId;
  final String title;
  final ProcessingStage stage;

  /// Started by the Student (the Process action or Retry). A job started by closing a session is not manual, and a
  /// session with nothing to process then ends without a notice.
  final bool manual;

  /// The variant that answered the last model call of this job, or null before the first answer (Requirement 31.13).
  final ModelVariant? produced;
  const ProcessingJob({
    required this.sessionId,
    required this.workspaceId,
    required this.title,
    this.stage = ProcessingStage.preparing,
    this.manual = false,
    this.produced,
  });

  ProcessingJob withStage(ProcessingStage next) => ProcessingJob(
    sessionId: sessionId,
    workspaceId: workspaceId,
    title: title,
    stage: next,
    manual: manual,
    produced: produced,
  );

  ProcessingJob withProduced(ModelVariant variant) => ProcessingJob(
    sessionId: sessionId,
    workspaceId: workspaceId,
    title: title,
    stage: stage,
    manual: manual,
    produced: variant,
  );
}

/// A failed job, kept until the Student retries or dismisses it (Requirement 55.9).
class ProcessingFailureNotice {
  final ProcessingJob job;
  final ProcessingFailure reason;
  const ProcessingFailureNotice(this.job, this.reason);
}

/// The queue of one device: one running job, the others waiting in the order of their requests (Requirement 55.6).
///
/// Property 69. The service drives it: [enqueue], [startNext], [advance], [finish]. A session has at most one job.
class ProcessingQueue {
  ProcessingJob? _running;
  final List<ProcessingJob> _waiting = [];
  ProcessingFailureNotice? _failure;

  ProcessingJob? get running => _running;
  List<ProcessingJob> get waiting => List.unmodifiable(_waiting);
  ProcessingFailureNotice? get failure => _failure;

  /// Jobs that run or wait, the running one first.
  List<ProcessingJob> get jobs => [?_running, ..._waiting];

  bool hasJob(String sessionId) => _running?.sessionId == sessionId || _waiting.any((j) => j.sessionId == sessionId);

  /// Adds [job] at the end. False (and no change) when the session already has a job. A failure notice of the same
  /// session is cleared, because this is its retry.
  bool enqueue(ProcessingJob job) {
    if (hasJob(job.sessionId)) return false;
    if (_failure?.job.sessionId == job.sessionId) _failure = null;
    _waiting.add(job);
    return true;
  }

  /// Moves the first waiting job to running when none runs. Returns it, or null.
  ProcessingJob? startNext() {
    if (_running != null || _waiting.isEmpty) return null;
    _running = _waiting.removeAt(0);
    return _running;
  }

  /// The running job moves to [stage]. Ignored when [sessionId] is not the running one.
  void advance(String sessionId, ProcessingStage stage) {
    final r = _running;
    if (r != null && r.sessionId == sessionId) _running = r.withStage(stage);
  }

  /// Records the variant that answered a call of the running job. Ignored when [sessionId] is not the running one.
  void setProduced(String sessionId, ModelVariant variant) {
    final r = _running;
    if (r != null && r.sessionId == sessionId) _running = r.withProduced(variant);
  }

  /// Ends the running job [sessionId] with [outcome]. A failure keeps a notice. Returns false when it did not run.
  bool finish(String sessionId, ProcessingOutcome outcome) {
    final r = _running;
    if (r == null || r.sessionId != sessionId) return false;
    _running = null;
    _failure = outcome is ProcessingFailed ? ProcessingFailureNotice(r, outcome.reason) : null;
    return true;
  }

  /// Removes a waiting job. Returns true when one was removed. The running job is cancelled by its token instead.
  bool removeWaiting(String sessionId) {
    final before = _waiting.length;
    _waiting.removeWhere((j) => j.sessionId == sessionId);
    return _waiting.length != before;
  }

  /// Removes every trace of [sessionId]: waiting job and failure notice. The running job is not touched (the service
  /// cancels it, and its [finish] clears it).
  void forget(String sessionId) {
    removeWaiting(sessionId);
    if (_failure?.job.sessionId == sessionId) _failure = null;
  }

  void dismissFailure() => _failure = null;

  /// Clears everything (sign-out). The service cancels the running job first.
  void clear() {
    _running = null;
    _waiting.clear();
    _failure = null;
  }
}
