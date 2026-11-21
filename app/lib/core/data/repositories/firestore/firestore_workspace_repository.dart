import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/workspace_repository.dart';

class FirestoreWorkspaceRepository implements WorkspaceRepository {
  final FirestoreRefs _refs;
  FirestoreWorkspaceRepository(this._refs);

  @override
  Stream<List<Membership>> watchMemberships(String uid) => _refs.membersGroup
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((s) => [for (final d in s.docs) d.data()]);

  @override
  Future<List<Membership>> memberships(String uid) async =>
      [for (final d in (await _refs.membersGroup.where('userId', isEqualTo: uid).get()).docs) d.data()];

  @override
  Future<Workspace?> workspace(String workspaceId) async => (await _refs.workspaces.doc(workspaceId).get()).data();

  @override
  Stream<Workspace?> watchWorkspace(String workspaceId) =>
      _refs.workspaces.doc(workspaceId).snapshots().map((s) => s.data());

  @override
  Future<bool> personalWorkspaceExists(String uid) async {
    final snapshot = await _refs.members(Workspace.personalId(uid)).doc(uid).get(const GetOptions(source: Source.server));
    return snapshot.exists;
  }

  @override
  Future<void> ensurePersonalWorkspace(String uid, {required String name}) async {
    if (await personalWorkspaceExists(uid)) return;
    final id = Workspace.personalId(uid);
    final batch = _refs.db.batch()
      ..set(_refs.workspaces.doc(id), Workspace(id: id, type: WorkspaceType.personal, ownerId: uid, name: name))
      ..set(
        _refs.members(id).doc(uid),
        Membership(id: uid, workspaceId: id, userId: uid, role: MembershipRole.owner),
      )
      ..set(_refs.balance(id).doc('current'), const Balance(availableMicro: 0));
    await batch.commit();
  }
}
