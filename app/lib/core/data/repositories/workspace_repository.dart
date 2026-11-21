import 'package:dwino_ai/core/data/models/workspace_models.dart';

/// Reads Workspaces and the signed-in user's Memberships. Release 1 has no client writes here beyond the
/// Personal_Workspace creation batch of the credits flow (task 10).
abstract interface class WorkspaceRepository {
  /// The user's Memberships across Workspaces (collection-group query by `userId`).
  Stream<List<Membership>> watchMemberships(String uid);

  Future<List<Membership>> memberships(String uid);

  Future<Workspace?> workspace(String workspaceId);

  Stream<Workspace?> watchWorkspace(String workspaceId);
}
