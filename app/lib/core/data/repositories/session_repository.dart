import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

/// Thrown when another device holds a live writer lease.
class LeaseHeldException implements Exception {
  final Lease holder;
  const LeaseHeldException(this.holder);
}

/// Creates, lists, renames and deletes sessions, and manages the writer lease.
abstract interface class SessionRepository {
  /// Creates the session with [deviceId] holding the lease, and returns its id.
  Future<String> create({
    required String workspaceId,
    required String ownerId,
    required String title,
    required String deviceId,
    String? assignmentId,
    Map<String, String> models = const {},
    String configVersion = '',
  });

  Future<Versioned<TutorSession>?> get(String sessionId, {bool fromServer = false});

  /// Listener on one session document. Attach it only while that session screen is visible.
  Stream<Versioned<TutorSession>?> watch(String sessionId);

  /// Sessions of one Workspace, newest update first, in pages of at most 25.
  Future<Page<Versioned<TutorSession>>> list(String workspaceId, String ownerId, {PageCursor? after, int? limit});

  Future<void> rename(String sessionId, String title);

  Future<void> updateObservation(String sessionId, String observation);

  /// Records that [role] is served by [modelId] after a fallback. This is the only change to a session's models
  /// that Requirement 18.3 allows; the resolved `models` stay as they were.
  Future<void> recordFallback(String sessionId, String role, String modelId);

  Future<void> setThumbnail(String sessionId, List<int> pngBytes);

  /// Deletes every event in batches of at most 400, then the session. Safe to call again after an interruption.
  Future<void> delete(String sessionId, {void Function(int deletedEvents)? onProgress});

  /// Takes the lease when it is free, expired or already ours. Throws [LeaseHeldException] otherwise.
  Future<Lease> acquireLease(String sessionId, String deviceId);

  /// Takes the lease from another device.
  Future<Lease> takeOverLease(String sessionId, String deviceId);

  /// Extends our lease. Throws [LeaseHeldException] when another device took over.
  Future<Lease> renewLease(String sessionId, String deviceId);

  /// Best effort; expiry releases the lease anyway.
  Future<void> releaseLease(String sessionId, String deviceId);
}
