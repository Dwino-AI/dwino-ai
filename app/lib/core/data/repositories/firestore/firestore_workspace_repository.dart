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
}
