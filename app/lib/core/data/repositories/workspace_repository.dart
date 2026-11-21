import 'package:dwino_ai/core/data/models/workspace_models.dart';

/// Reads Workspaces and the signed-in user's Memberships. The only client write is the Personal_Workspace creation
/// batch at the end of onboarding.
abstract interface class WorkspaceRepository {
  /// The user's Memberships across Workspaces (collection-group query by `userId`).
  Stream<List<Membership>> watchMemberships(String uid);

  Future<List<Membership>> memberships(String uid);

  Future<Workspace?> workspace(String workspaceId);

  Stream<Workspace?> watchWorkspace(String workspaceId);

  /// Whether the Personal_Workspace of [uid] exists. Reads the owner Membership, which the batch writes together
  /// with the workspace, because the workspace itself is readable only by members.
  Future<bool> personalWorkspaceExists(String uid);

  /// Creates the Personal_Workspace `p-{uid}`, its owner Membership and a zero balance in one batch, with no ledger
  /// entry (Requirements 7.1, 10.6). Idempotent: does nothing when it already exists. The User_Profile must already
  /// have `onboardingComplete` true, which the rules check.
  Future<void> ensurePersonalWorkspace(String uid, {required String name});
}
