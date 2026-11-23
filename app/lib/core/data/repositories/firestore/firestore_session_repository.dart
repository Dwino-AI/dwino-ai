import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/lease_logic.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_tombstones.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';

class FirestoreSessionRepository implements SessionRepository {
  /// Documents deleted per batch.
  static const int deleteBatchSize = 400;

  final FirestoreRefs _refs;
  final ServerClock _clock;
  FirestoreSessionRepository(this._refs, this._clock);

  DocumentReference<Map<String, dynamic>> _raw(String id) => _refs.db.doc('sessions/$id');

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
    final doc = _refs.sessions.doc();
    final session = TutorSession(
      id: doc.id,
      workspaceId: workspaceId,
      ownerId: ownerId,
      assignmentId: assignmentId,
      title: title,
      models: models,
      configVersion: configVersion,
      lease: Lease(deviceId: deviceId, expiresAt: _clock.now().add(kLeaseTtl)),
    );
    await doc.set(Current(session));
    return doc.id;
  }

  @override
  Future<Versioned<TutorSession>?> get(String sessionId, {bool fromServer = false}) async =>
      (await _refs.sessions.doc(sessionId).get(sourceOptions(fromServer))).data();

  @override
  Stream<Versioned<TutorSession>?> watch(String sessionId) =>
      _refs.sessions.doc(sessionId).snapshots().map((s) => s.data());

  @override
  Future<Page<Versioned<TutorSession>>> list(String workspaceId, String ownerId, {PageCursor? after, int? limit}) =>
      readPage(
        _refs.sessions
            .where('workspaceId', isEqualTo: workspaceId)
            .where('ownerId', isEqualTo: ownerId)
            .orderBy('updatedAt', descending: true),
        after: after,
        limit: limit,
        map: (d) => d.data(),
      );

  @override
  Future<void> rename(String sessionId, String title) =>
      _raw(sessionId).update({'title': title, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> updateObservation(String sessionId, String observation) =>
      _raw(sessionId).update({'observation': observation, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> recordFallback(String sessionId, String role, String modelId) =>
      _raw(sessionId).update({'fallbacks.$role': modelId, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> setThumbnail(String sessionId, List<int> pngBytes) =>
      _raw(sessionId)
          .update({'thumbnail': Blob(Uint8List.fromList(pngBytes)), 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> delete(String sessionId, {void Function(int deletedEvents)? onProgress}) async {
    final events = _refs.db.collection('sessions/$sessionId/events');
    // The owner is needed for the tombstone that tells the search index to forget the session. The session document
    // still exists on a resumed deletion, because it is removed last.
    final ownerId = (await _raw(sessionId).get()).data()?['ownerId'] as String?;
    var deleted = 0;
    while (true) {
      final snapshot = await events.limit(deleteBatchSize).get();
      if (snapshot.docs.isEmpty) break;
      final batch = _refs.db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      deleted += snapshot.docs.length;
      onProgress?.call(deleted);
    }
    // The session goes last, so an interrupted deletion can resume while the session still exists.
    final last = _refs.db.batch()..delete(_raw(sessionId));
    if (ownerId != null) last.set(_refs.tombstones(ownerId).doc(), newTombstone('sessions', sessionId, _clock.now()));
    await last.commit();
  }

  Lease? _leaseOf(Map<String, dynamic>? data) {
    final raw = data?['lease'];
    return raw is Map<String, dynamic> ? Lease.fromJson(raw) : null;
  }

  Future<Lease> _writeLease(String sessionId, LeaseOutcome Function(Lease? current, DateTime serverNow) decide) {
    return _refs.db.runTransaction((tx) async {
      final snapshot = await tx.get(_raw(sessionId));
      final outcome = decide(_leaseOf(snapshot.data()), _clock.now());
      switch (outcome) {
        case LeaseHeld(:final holder):
          throw LeaseHeldException(holder);
        case LeaseGranted(:final lease):
          // Only the lease changes: `updatedAt` stays, so a renewal never reorders the session list.
          tx.update(_raw(sessionId), {'lease': lease.toJson()});
          return lease;
      }
    });
  }

  @override
  Future<Lease> acquireLease(String sessionId, String deviceId) => _writeLease(
    sessionId,
    (current, now) => LeaseLogic.acquire(current: current, deviceId: deviceId, serverNow: now),
  );

  @override
  Future<Lease> takeOverLease(String sessionId, String deviceId) => _writeLease(
    sessionId,
    (current, now) => LeaseLogic.acquire(current: current, deviceId: deviceId, serverNow: now, takeOver: true),
  );

  @override
  Future<Lease> renewLease(String sessionId, String deviceId) =>
      _writeLease(sessionId, (current, now) => LeaseLogic.renew(current: current, deviceId: deviceId, serverNow: now));

  @override
  Future<void> releaseLease(String sessionId, String deviceId) async {
    await _refs.db.runTransaction((tx) async {
      final snapshot = await tx.get(_raw(sessionId));
      final current = _leaseOf(snapshot.data());
      if (current == null || current.deviceId != deviceId) return;
      // The rules need a lease to exist, so release by expiring it.
      tx.update(_raw(sessionId), {'lease': Lease(deviceId: deviceId, expiresAt: _clock.now()).toJson()});
    });
  }
}
