import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

class FirestoreCreditsRepository implements CreditsRepository {
  final FirestoreRefs _refs;
  FirestoreCreditsRepository(this._refs);

  @override
  Stream<Balance?> watchBalance(String workspaceId) =>
      _refs.balance(workspaceId).doc('current').snapshots().map((s) => s.data());

  @override
  Future<Balance?> balance(String workspaceId, {bool fromServer = false}) async =>
      (await _refs.balance(workspaceId).doc('current').get(sourceOptions(fromServer))).data();

  @override
  Future<Page<LedgerEntry>> ledger(String workspaceId, String actorId, {PageCursor? after, int? limit}) => readPage(
    _refs.ledger(workspaceId).where('actorId', isEqualTo: actorId).orderBy('createdAt', descending: true),
    after: after,
    limit: limit,
    map: (d) => d.data(),
  );

  @override
  Future<DailyUsage?> usage(
    String workspaceId, {
    required int day,
    required String uid,
    bool fromServer = false,
  }) async => (await _refs.usage(workspaceId).doc(DailyUsage.idFor(day, uid)).get(sourceOptions(fromServer))).data();

  @override
  Future<LimitsDocument?> limits({bool fromServer = false}) async =>
      (await _refs.limits.get(sourceOptions(fromServer))).data();
}
