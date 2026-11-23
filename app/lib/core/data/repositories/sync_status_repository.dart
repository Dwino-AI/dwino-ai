import 'package:dwino_ai/core/services/connectivity_state.dart';

/// Snapshot metadata of a document the signed-in user always has, to tell whether Firestore reaches the server and
/// whether writes are waiting (Requirement 34).
abstract interface class SyncStatusRepository {
  Stream<SyncMetadata> watch(String uid);
}
