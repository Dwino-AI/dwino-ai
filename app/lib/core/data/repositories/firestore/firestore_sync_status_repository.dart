import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/sync_status_repository.dart';
import 'package:dwino_ai/core/services/connectivity_state.dart';

class FirestoreSyncStatusRepository implements SyncStatusRepository {
  final FirestoreRefs _refs;
  FirestoreSyncStatusRepository(this._refs);

  /// The profile document with metadata changes: a metadata-only change bills no read, and the document is already
  /// in the cache.
  @override
  Stream<SyncMetadata> watch(String uid) => _refs.db
      .doc('users/$uid')
      .snapshots(includeMetadataChanges: true)
      .map((s) => SyncMetadata(fromCache: s.metadata.isFromCache, hasPendingWrites: s.metadata.hasPendingWrites));
}
