import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_tombstones.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/summary_repository.dart';

class FirestoreMemoryRepository implements MemoryRepository {
  final FirestoreRefs _refs;
  FirestoreMemoryRepository(this._refs);

  @override
  Future<StudentMemory?> get(String uid) async => (await _refs.memory(uid).doc('current').get()).data();

  @override
  Stream<StudentMemory?> watch(String uid) => _refs.memory(uid).doc('current').snapshots().map((s) => s.data());

  @override
  Future<void> save(String uid, String text) => _refs.memory(uid).doc('current').set(StudentMemory(text: text));

  @override
  Future<void> clear(String uid) => _refs.memory(uid).doc('current').delete();
}

class FirestoreCompanionRepository implements CompanionRepository {
  final FirestoreRefs _refs;
  final DateTime Function() _now;
  FirestoreCompanionRepository(this._refs, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  @override
  Future<Page<CompanionResult>> list(String uid, String workspaceId, {PageCursor? after, int? limit}) => readPage(
    _refs.companionResults(uid).where('workspaceId', isEqualTo: workspaceId).orderBy('updatedAt', descending: true),
    after: after,
    limit: limit,
    map: (d) => d.data(),
  );

  @override
  Future<String> save(String uid, CompanionResult result) async => (await _refs.companionResults(uid).add(result)).id;

  @override
  Future<void> delete(String uid, String resultId) {
    final batch = _refs.db.batch();
    batch.delete(_refs.companionResults(uid).doc(resultId));
    batch.set(_refs.tombstones(uid).doc(), newTombstone('companionResults', resultId, _now()));
    return batch.commit();
  }
}

class FirestoreSummaryRepository implements SummaryRepository {
  final FirestoreRefs _refs;
  FirestoreSummaryRepository(this._refs);

  @override
  Future<SessionSummary?> get(String sessionId) async => (await _refs.summaries.doc(sessionId).get()).data();

  @override
  Future<SessionSummary> createOnce(SessionSummary summary) {
    final doc = _refs.summaries.doc(summary.id);
    // The transaction re-runs when another client creates the document first, and then returns that document.
    return _refs.db.runTransaction((tx) async {
      final existing = (await tx.get(doc)).data();
      if (existing != null) return existing;
      tx.set(doc, summary);
      return summary;
    });
  }

  @override
  Future<void> store(SessionSummary summary, {required bool replace}) {
    final batch = _refs.db.batch();
    if (replace) {
      // A plain update keeps `ownerId`, `workspaceId`, `createdAt` and `createdBy`, which the rules do not let change.
      batch.update(_refs.db.doc('sessionSummaries/${summary.id}'), {
        'text': summary.text,
        'highlights': summary.highlights,
        'sourceSeq': summary.sourceSeq,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      batch.set(_refs.summaries.doc(summary.id), summary);
    }
    batch.update(_refs.db.doc('sessions/${summary.id}'), {'hasSummary': true});
    return batch.commit();
  }
}
