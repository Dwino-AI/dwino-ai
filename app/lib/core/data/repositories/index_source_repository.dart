import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';

/// The documents the Retrieval_Index is built from (Requirement 33). Each collection is read the same way: the
/// documents of one user whose `updatedAt` is after a checkpoint, oldest first, at most [limit] per call, and a
/// listener on the same query for the foreground. Release 1 reads the user's own documents across all of their
/// Workspaces, which the declared owner indexes serve.
abstract interface class IndexSourceRepository {
  Future<List<Versioned<TutorSession>>> sessionsChangedSince(String ownerId, DateTime since, {int limit = 100});
  Stream<List<Versioned<TutorSession>>> watchSessionsChangedSince(String ownerId, DateTime since);

  Future<List<SessionSummary>> summariesChangedSince(String ownerId, DateTime since, {int limit = 100});
  Stream<List<SessionSummary>> watchSummariesChangedSince(String ownerId, DateTime since);

  Future<List<CompanionResult>> companionResultsChangedSince(String uid, DateTime since, {int limit = 100});
  Stream<List<CompanionResult>> watchCompanionResultsChangedSince(String uid, DateTime since);

  /// Deletion tombstones, which tell the sync to remove a document from the index.
  Future<List<Tombstone>> tombstonesChangedSince(String uid, DateTime since, {int limit = 100});
  Stream<List<Tombstone>> watchTombstonesChangedSince(String uid, DateTime since);
}
