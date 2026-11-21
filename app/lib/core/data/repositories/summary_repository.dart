import 'package:dwino_ai/core/data/models/content_models.dart';

abstract interface class SummaryRepository {
  Future<SessionSummary?> get(String sessionId);

  /// Creates the summary once. When one already exists (another client won the race), returns the existing one.
  Future<SessionSummary> createOnce(SessionSummary summary);
}
