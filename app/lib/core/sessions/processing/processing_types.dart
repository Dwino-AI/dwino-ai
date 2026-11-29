// The states, stages and job queue of Session_Processing (Requirement 55, design "Session processing"). Pure Dart.
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';

/// What the session list shows for a session (Requirement 55.11).
enum ProcessingState { unprocessed, processing, processed }

/// The persisted flag `hasSummary` is `processed`; a job of this device makes it `processing`, also while a changed
/// session is processed again (Requirement 55.13).
ProcessingState processingStateOf({required bool hasSummary, required bool hasJob}) =>
    hasJob ? ProcessingState.processing : (hasSummary ? ProcessingState.processed : ProcessingState.unprocessed);

/// The stages of a job, in order (Requirement 55.2).
enum ProcessingStage { preparing, optimizing, summarizing, indexing }

/// Why a job ended without a result (Requirement 55.9). The session stays as it was.
enum ProcessingFailure { offline, insufficientCredits, modelFailed, timeout, storageFailed, nothingToProcess }

/// How a job ended.
sealed class ProcessingOutcome {
  const ProcessingOutcome();
}

/// The summary is stored and the session is `processed`.
final class ProcessingProcessed extends ProcessingOutcome {
  /// The variant that produced the summary, or null when no model call was needed or it is not known.
  final ModelVariant? produced;

  /// The Cloud model that produced it, when the cloud did and its name is known.
  final String? cloudModelName;
  const ProcessingProcessed({this.produced, this.cloudModelName});
}

/// What the completion notice names as the model (Requirement 55.17, 55.9). [name] is the Cloud model name when the
/// cloud produced the summary and the name is known; otherwise the UI turns [variant] into "the on-device model" or
/// "the cloud model".
class CompletionModelLabel {
  final String? name;
  final ModelVariant variant;
  const CompletionModelLabel.named(String this.name) : variant = ModelVariant.cloud;
  const CompletionModelLabel.variant(this.variant) : name = null;

  @override
  bool operator ==(Object other) => other is CompletionModelLabel && other.name == name && other.variant == variant;

  @override
  int get hashCode => Object.hash(name, variant);
}

/// The model to name in the completion notice. An unknown variant reads as the cloud.
CompletionModelLabel completionModelLabel(ModelVariant? producedVariant, String? cloudModelName) {
  if (producedVariant == ModelVariant.onDevice) return const CompletionModelLabel.variant(ModelVariant.onDevice);
  final name = cloudModelName?.trim();
  if (name != null && name.isNotEmpty) return CompletionModelLabel.named(name);
  return const CompletionModelLabel.variant(ModelVariant.cloud);
}

/// False while [sessionId] has a running or waiting job (Requirement 55.16). [jobs] are the jobs of the device.
bool canOpenSession(String sessionId, Iterable<ProcessingJob> jobs) => !jobs.any((j) => j.sessionId == sessionId);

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

/// The Student_Turns of [events] that have no transcript, with the length of their video: what Session_Processing
/// transcribes in one batch before it summarizes (Requirement 55.2).
List<({int seq, int durationMs})> turnsWithoutTranscript(Iterable<SessionEvent> events) => [
  for (final e in events)
    if (e.payload case StudentTurnPayload(:final transcript, :final durationMs) when transcript?.trim().isEmpty ?? true)
      (seq: e.seq, durationMs: durationMs),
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

  /// The Cloud model that answered the last call when the cloud did, if known.
  final String? cloudModelName;
  const ProcessingJob({
    required this.sessionId,
    required this.workspaceId,
    required this.title,
    this.stage = ProcessingStage.preparing,
    this.manual = false,
    this.produced,
    this.cloudModelName,
  });

  ProcessingJob withStage(ProcessingStage next) => ProcessingJob(
    sessionId: sessionId,
    workspaceId: workspaceId,
    title: title,
    stage: next,
    manual: manual,
    produced: produced,
    cloudModelName: cloudModelName,
  );

  ProcessingJob withProduced(ModelVariant variant, {String? cloudModelName}) => ProcessingJob(
    sessionId: sessionId,
    workspaceId: workspaceId,
    title: title,
    stage: stage,
    manual: manual,
    produced: variant,
    cloudModelName: variant == ModelVariant.cloud ? cloudModelName : null,
  );
}

/// A failed job, kept until the Student retries or dismisses it (Requirement 55.9).
class ProcessingFailureNotice {
  final ProcessingJob job;
  final ProcessingFailure reason;
  const ProcessingFailureNotice(this.job, this.reason);
}

/// A job that ended with a stored summary, kept until the Student dismisses it (Requirement 55.17).
class ProcessingCompletionNotice {
  final ProcessingJob job;
  final ModelVariant? produced;
  final String? cloudModelName;
  const ProcessingCompletionNotice(this.job, {this.produced, this.cloudModelName});

  CompletionModelLabel get model => completionModelLabel(produced, cloudModelName);
}

/// The queue of one device: one running job, the others waiting in the order of their requests (Requirement 55.6).
///
/// Property 69. The service drives it: [enqueue], [startNext], [advance], [finish]. A session has at most one job.
class ProcessingQueue {
  ProcessingJob? _running;
  final List<ProcessingJob> _waiting = [];
  ProcessingFailureNotice? _failure;
  ProcessingCompletionNotice? _completion;

  ProcessingCompletionNotice? get completion => _completion;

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
  void setProduced(String sessionId, ModelVariant variant, {String? cloudModelName}) {
    final r = _running;
    if (r != null && r.sessionId == sessionId) _running = r.withProduced(variant, cloudModelName: cloudModelName);
  }

  /// Ends the running job [sessionId] with [outcome]. A failure keeps a failure notice and a success a completion
  /// notice; each replaces the older one of its kind and the other kind stays. A cancelled job leaves none. Returns false when it did not run.
  bool finish(String sessionId, ProcessingOutcome outcome) {
    final r = _running;
    if (r == null || r.sessionId != sessionId) return false;
    _running = null;
    switch (outcome) {
      case ProcessingFailed(:final reason):
        _failure = ProcessingFailureNotice(r, reason);
      case ProcessingProcessed(:final produced, :final cloudModelName):
        _completion = ProcessingCompletionNotice(r, produced: produced, cloudModelName: cloudModelName);
      case ProcessingCancelled():
        break;
    }
    return true;
  }

  /// Removes a waiting job. Returns true when one was removed. The running job is cancelled by its token instead.
  bool removeWaiting(String sessionId) {
    final before = _waiting.length;
    _waiting.removeWhere((j) => j.sessionId == sessionId);
    return _waiting.length != before;
  }

  /// Removes every trace of [sessionId]: waiting job and notices. The running job is not touched (the service
  /// cancels it, and its [finish] clears it).
  void forget(String sessionId) {
    removeWaiting(sessionId);
    if (_failure?.job.sessionId == sessionId) _failure = null;
    if (_completion?.job.sessionId == sessionId) _completion = null;
  }

  void dismissFailure() => _failure = null;

  void dismissCompletion() => _completion = null;

  /// Clears everything (sign-out). The service cancels the running job first.
  void clear() {
    _running = null;
    _waiting.clear();
    _failure = null;
    _completion = null;
  }
}
