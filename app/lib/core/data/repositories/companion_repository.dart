import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

abstract interface class CompanionRepository {
  /// Results of one Workspace, newest first.
  Future<Page<CompanionResult>> list(String uid, String workspaceId, {PageCursor? after, int? limit});

  /// Stores a result and returns its id.
  Future<String> save(String uid, CompanionResult result);

  /// Deletes a result and writes a tombstone so the search index removes it.
  Future<void> delete(String uid, String resultId);

  /// Results changed after [since], oldest first, for the index sync.
  Future<List<CompanionResult>> changedSince(String uid, DateTime since, {int limit = 100});
}
