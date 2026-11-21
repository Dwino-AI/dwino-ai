import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';

class FirestoreCreditRequestRepository implements CreditRequestRepository {
  final FirestoreRefs _refs;
  FirestoreCreditRequestRepository(this._refs);

  DocumentReference<CreditRequest> _doc(String workspaceId) => _refs.creditRequests.doc(workspaceId);

  @override
  Stream<CreditRequest?> watch(String workspaceId) => _doc(workspaceId).snapshots().map((s) => s.data());

  @override
  Future<CreditRequest?> get(String workspaceId, {bool fromServer = false}) async =>
      (await _doc(workspaceId).get(sourceOptions(fromServer))).data();

  @override
  Future<CreditRequest> submit({
    required String workspaceId,
    required String requesterId,
    required String purpose,
    String? organization,
  }) async {
    final text = purpose.trim();
    final org = organization?.trim();
    if (text.isEmpty || text.length > CreditRequest.maxPurposeLength) {
      throw const CreditRequestRejected('purpose');
    }
    if (org != null && org.length > CreditRequest.maxOrganizationLength) {
      throw const CreditRequestRejected('organization');
    }
    final raw = _refs.db.doc('creditRequests/$workspaceId');
    return _refs.db.runTransaction((tx) async {
      // Raw read, so the stored createdAt is written back unchanged (a DateTime would lose precision on the web,
      // and the rules require the exact value).
      final snapshot = await tx.get(raw);
      final existing = snapshot.exists ? CreditRequest.fromJson({...snapshot.data()!, 'id': snapshot.id}) : null;
      if (existing != null && existing.status == CreditRequestStatus.pending) {
        throw const CreditRequestRejected('pending');
      }
      final next = CreditRequest(
        id: workspaceId,
        workspaceId: workspaceId,
        requesterId: requesterId,
        purpose: text,
        organization: (org == null || org.isEmpty) ? null : org,
        attempt: (existing?.attempt ?? 0) + 1,
      );
      final data = next.toJson();
      // A whole-document write, so no decision field of the earlier attempt survives; createdAt is kept.
      final createdAt = snapshot.data()?['createdAt'];
      tx.set(raw, {...data, 'createdAt': ?(existing == null ? null : createdAt)});
      return next;
    });
  }
}
