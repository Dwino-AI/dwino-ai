import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/index_source_repository.dart';

class FirestoreIndexSourceRepository implements IndexSourceRepository {
  final FirestoreRefs _refs;
  FirestoreIndexSourceRepository(this._refs);

  Query<Versioned<TutorSession>> _sessions(String ownerId, DateTime since) => _refs.sessions
      .where('ownerId', isEqualTo: ownerId)
      .where('updatedAt', isGreaterThan: Timestamp.fromDate(since))
      .orderBy('updatedAt');

  Query<SessionSummary> _summaries(String ownerId, DateTime since) => _refs.summaries
      .where('ownerId', isEqualTo: ownerId)
      .where('updatedAt', isGreaterThan: Timestamp.fromDate(since))
      .orderBy('updatedAt');

  Query<CompanionResult> _companion(String uid, DateTime since) =>
      _refs.companionResults(uid).where('updatedAt', isGreaterThan: Timestamp.fromDate(since)).orderBy('updatedAt');

  Query<Tombstone> _tombstones(String uid, DateTime since) =>
      _refs.tombstones(uid).where('updatedAt', isGreaterThan: Timestamp.fromDate(since)).orderBy('updatedAt');

  Future<List<T>> _get<T>(Query<T> query, int limit) async {
    final snapshot = await query.limit(limit).get();
    return [for (final d in snapshot.docs) d.data()];
  }

  Stream<List<T>> _watch<T>(Query<T> query) => query.snapshots().map((s) => [for (final d in s.docs) d.data()]);

  @override
  Future<List<Versioned<TutorSession>>> sessionsChangedSince(String ownerId, DateTime since, {int limit = 100}) =>
      _get(_sessions(ownerId, since), limit);

  @override
  Stream<List<Versioned<TutorSession>>> watchSessionsChangedSince(String ownerId, DateTime since) =>
      _watch(_sessions(ownerId, since));

  @override
  Future<List<SessionSummary>> summariesChangedSince(String ownerId, DateTime since, {int limit = 100}) =>
      _get(_summaries(ownerId, since), limit);

  @override
  Stream<List<SessionSummary>> watchSummariesChangedSince(String ownerId, DateTime since) =>
      _watch(_summaries(ownerId, since));

  @override
  Future<List<CompanionResult>> companionResultsChangedSince(String uid, DateTime since, {int limit = 100}) =>
      _get(_companion(uid, since), limit);

  @override
  Stream<List<CompanionResult>> watchCompanionResultsChangedSince(String uid, DateTime since) =>
      _watch(_companion(uid, since));

  @override
  Future<List<Tombstone>> tombstonesChangedSince(String uid, DateTime since, {int limit = 100}) =>
      _get(_tombstones(uid, since), limit);

  @override
  Stream<List<Tombstone>> watchTombstonesChangedSince(String uid, DateTime since) => _watch(_tombstones(uid, since));
}
