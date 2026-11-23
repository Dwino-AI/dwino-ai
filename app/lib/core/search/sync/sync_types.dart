// Types of the Retrieval_Index sync (design A9, Requirement 33). Pure Dart.
import 'package:dwino_ai/core/search/index_types.dart';

/// One changed source document, already mapped for the index.
class SyncChange {
  /// The document's `updatedAt`; the checkpoint is built from it.
  final DateTime updatedAt;

  /// The document to index, or null when this change only removes entries.
  final IndexDocument? upsert;

  /// Index document ids to remove: a deleted source (tombstone), or a source whose text became empty.
  final List<String> remove;

  const SyncChange({required this.updatedAt, this.upsert, this.remove = const []});
}

/// One synced collection. Documents come oldest first, so a checkpoint is a plain timestamp.
abstract interface class SyncSource {
  /// Checkpoint key. Release 1 has one key per collection (the user's own documents across all Workspaces); teacher
  /// scope (Phase 2d) adds the Workspace to the key.
  String get key;

  /// Changes with `updatedAt` after [after], oldest first, at most [limit].
  Future<List<SyncChange>> fetch(DateTime after, int limit);

  /// Changes after [after] as they happen. Used only in the foreground and while connected.
  Stream<List<SyncChange>> watch(DateTime after);
}

/// Pages are at most 100 documents (Requirement 33.3).
const int kSyncPageSize = 100;
