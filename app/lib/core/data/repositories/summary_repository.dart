import 'package:dwino_ai/core/data/models/content_models.dart';

abstract interface class SummaryRepository {
  Future<SessionSummary?> get(String sessionId);

  /// Creates the summary once. When one already exists (another client won the race), returns the existing one.
  Future<SessionSummary> createOnce(SessionSummary summary);

  /// Session_Processing: stores [summary] and sets `hasSummary` on its session in one batch, without changing the
  /// session's `updatedAt` (so the list order does not move). With [replace] the existing summary keeps its identity
  /// fields and gets the new text, highlights and `sourceSeq`; without it the summary is created. Session owner only.
  ///
  /// The returned future completes when the server acknowledges the batch, which an offline device only gets later.
  /// Callers that must not wait ignore it and handle its error.
  Future<void> store(SessionSummary summary, {required bool replace});
}
