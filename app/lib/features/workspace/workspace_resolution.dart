// Pure Active_Workspace rules (Requirement 7, Property 56). No Flutter or Firebase imports.
import 'package:dwino_ai/core/data/models/enums.dart';

class ActiveWorkspaceResolution {
  final String workspaceId;

  /// True when a persisted choice was dropped because its Membership ended (Requirement 7.8).
  final bool fellBackWithNotice;
  const ActiveWorkspaceResolution(this.workspaceId, {this.fellBackWithNotice = false});

  @override
  bool operator ==(Object other) =>
      other is ActiveWorkspaceResolution &&
      other.workspaceId == workspaceId &&
      other.fellBackWithNotice == fellBackWithNotice;

  @override
  int get hashCode => Object.hash(workspaceId, fellBackWithNotice);
}

/// The routed workspace when the user is a member, else the persisted one when still valid, else the
/// Personal_Workspace. The Personal_Workspace is always a valid choice.
ActiveWorkspaceResolution resolveActiveWorkspace({
  required String? routed,
  required String? persisted,
  required Set<String> memberships,
  required String personalId,
}) {
  bool valid(String? id) => id != null && (id == personalId || memberships.contains(id));
  if (valid(routed)) return ActiveWorkspaceResolution(routed!);
  if (valid(persisted)) return ActiveWorkspaceResolution(persisted!);
  return ActiveWorkspaceResolution(personalId, fellBackWithNotice: persisted != null);
}

/// A session may start freely in a Personal_Workspace, and in a Teacher_Workspace only with an assignment that
/// targets the Student (Requirements 7.10, 48).
bool canStartSession({required WorkspaceType type, required bool hasAssignmentForStudent}) => switch (type) {
  WorkspaceType.personal => true,
  WorkspaceType.teacher => hasAssignmentForStudent,
  WorkspaceType.unknown => false,
};
