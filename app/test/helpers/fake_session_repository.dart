import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/lease_logic.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';

class _Cursor implements PageCursor {
  final int index;
  const _Cursor(this.index);
}

/// In-memory [SessionRepository]. Events are only counted: deletion removes them in batches of 400 like the real
/// repository, and can be made to fail after some batches to test resuming.
class FakeSessionRepository implements SessionRepository {
  final Map<String, TutorSession> sessions = {};
  final Map<String, int> eventCounts = {};
  final Map<String, Map<String, Object?>> forward = {};
  DateTime now = DateTime.utc(2026, 11, 21, 12);
  int _next = 0;

  /// Throws on the n-th batch of the next delete (1-based), then clears itself.
  int? failDeleteAtBatch;
  bool failRename = false;
  bool failCreate = false;
  bool offline = false;
  final List<String> calls = [];

  TutorSession seed(
    String id, {
    String workspaceId = 'p-u1',
    String ownerId = 'u1',
    String title = 'Session',
    DateTime? updatedAt,
    int events = 0,
    Lease? lease,
  }) {
    final s = TutorSession(
      id: id,
      workspaceId: workspaceId,
      ownerId: ownerId,
      title: title,
      updatedAt: updatedAt,
      lease: lease,
    );
    sessions[id] = s;
    eventCounts[id] = events;
    return s;
  }

  @override
  Future<String> create({
    required String workspaceId,
    required String ownerId,
    required String title,
    required String deviceId,
    String? assignmentId,
    Map<String, String> models = const {},
    String configVersion = '',
  }) async {
    calls.add('create');
    if (failCreate) throw StateError('create failed');
    final id = 's${++_next}';
    sessions[id] = TutorSession(
      id: id,
      workspaceId: workspaceId,
      ownerId: ownerId,
      title: title,
      models: models,
      configVersion: configVersion,
      updatedAt: now,
      lease: Lease(deviceId: deviceId, expiresAt: now.add(kLeaseTtl)),
    );
    eventCounts[id] = 0;
    return id;
  }

  @override
  Future<Versioned<TutorSession>?> get(String sessionId, {bool fromServer = false}) async {
    final raw = forward[sessionId];
    if (raw != null) return Forward(raw: raw, schemaVersion: 99);
    final s = sessions[sessionId];
    return s == null ? null : Current(s);
  }

  @override
  Stream<Versioned<TutorSession>?> watch(String sessionId) async* {
    yield await get(sessionId);
  }

  @override
  Future<Page<Versioned<TutorSession>>> list(
    String workspaceId,
    String ownerId, {
    PageCursor? after,
    int? limit,
  }) async {
    final size = clampPageSize(limit);
    final all = [
      for (final s in sessions.values)
        if (s.workspaceId == workspaceId && s.ownerId == ownerId) s,
      for (final f in forward.values)
        if (f['workspaceId'] == workspaceId && f['ownerId'] == ownerId)
          TutorSession(
            id: f['id']! as String,
            workspaceId: workspaceId,
            ownerId: ownerId,
            title: '',
            updatedAt: f['updatedAt'] as DateTime?,
          ),
    ];
    // Newest update first; a pending timestamp counts as newest. Ties by id, as the real query's document order.
    all.sort((a, b) {
      final x = a.updatedAt, y = b.updatedAt;
      if (x == null && y == null) return a.id.compareTo(b.id);
      if (x == null) return -1;
      if (y == null) return 1;
      final c = y.compareTo(x);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    final start = after is _Cursor ? after.index : 0;
    final end = (start + size) > all.length ? all.length : start + size;
    final items = <Versioned<TutorSession>>[
      for (final s in all.sublist(start, end))
        forward.containsKey(s.id) ? Forward<TutorSession>(raw: forward[s.id]!, schemaVersion: 99) : Current(s),
    ];
    return Page(items: items, next: end < all.length ? _Cursor(end) : null);
  }

  @override
  Future<void> rename(String sessionId, String title) async {
    if (failRename) throw StateError('rename failed');
    final s = sessions[sessionId]!;
    sessions[sessionId] = TutorSession(
      id: s.id,
      workspaceId: s.workspaceId,
      ownerId: s.ownerId,
      title: title,
      updatedAt: now,
      lease: s.lease,
    );
  }

  final Map<String, Map<String, String>> fallbacks = {};

  @override
  Future<void> recordFallback(String sessionId, String role, String modelId) async {
    (fallbacks[sessionId] ??= {})[role] = modelId;
  }

  @override
  Future<void> updateObservation(String sessionId, String observation) async {}

  @override
  Future<void> setThumbnail(String sessionId, List<int> pngBytes) async {}

  @override
  Future<void> delete(String sessionId, {void Function(int deletedEvents)? onProgress}) async {
    calls.add('delete:$sessionId');
    var deleted = 0;
    var batch = 0;
    while ((eventCounts[sessionId] ?? 0) > 0) {
      batch++;
      if (failDeleteAtBatch == batch) {
        failDeleteAtBatch = null;
        throw StateError('interrupted');
      }
      final n = eventCounts[sessionId]! > 400 ? 400 : eventCounts[sessionId]!;
      eventCounts[sessionId] = eventCounts[sessionId]! - n;
      deleted += n;
      onProgress?.call(deleted);
    }
    sessions.remove(sessionId);
    forward.remove(sessionId);
    eventCounts.remove(sessionId);
  }

  Lease? leaseOf(String id) => sessions[id]?.lease;

  Future<Lease> _write(String id, String deviceId, {bool takeOver = false}) async {
    if (offline) throw StateError('offline');
    final s = sessions[id]!;
    final outcome = LeaseLogic.acquire(current: s.lease, deviceId: deviceId, serverNow: now, takeOver: takeOver);
    switch (outcome) {
      case LeaseHeld(:final holder):
        throw LeaseHeldException(holder);
      case LeaseGranted(:final lease):
        sessions[id] = TutorSession(
          id: s.id,
          workspaceId: s.workspaceId,
          ownerId: s.ownerId,
          title: s.title,
          updatedAt: s.updatedAt,
          lease: lease,
        );
        return lease;
    }
  }

  @override
  Future<Lease> acquireLease(String sessionId, String deviceId) {
    calls.add('acquire');
    return _write(sessionId, deviceId);
  }

  @override
  Future<Lease> takeOverLease(String sessionId, String deviceId) {
    calls.add('takeOver');
    return _write(sessionId, deviceId, takeOver: true);
  }

  @override
  Future<Lease> renewLease(String sessionId, String deviceId) {
    calls.add('renew');
    final s = sessions[sessionId]!;
    final outcome = LeaseLogic.renew(current: s.lease, deviceId: deviceId, serverNow: now);
    if (outcome is LeaseHeld) throw LeaseHeldException(outcome.holder);
    return _write(sessionId, deviceId);
  }

  @override
  Future<void> releaseLease(String sessionId, String deviceId) async {
    calls.add('release');
    final s = sessions[sessionId];
    if (s == null || s.lease?.deviceId != deviceId) return;
    sessions[sessionId] = TutorSession(
      id: s.id,
      workspaceId: s.workspaceId,
      ownerId: s.ownerId,
      title: s.title,
      updatedAt: s.updatedAt,
      lease: Lease(deviceId: deviceId, expiresAt: now.subtract(const Duration(seconds: 1))),
    );
  }
}
