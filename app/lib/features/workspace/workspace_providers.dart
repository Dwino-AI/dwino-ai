import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/workspace/workspace_resolution.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/workspace/workspace_providers.g.dart';

/// Active Memberships of the signed-in user across Workspaces (collection-group query).
@Riverpod(keepAlive: true)
Stream<List<Membership>> memberships(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(workspaceRepositoryProvider)
      .watchMemberships(uid)
      .map((all) => [for (final m in all) if (m.status == MembershipStatus.active) m]);
}

/// The Workspace document, for names and types. Auto-disposed with its screen.
@riverpod
Stream<Workspace?> workspace(Ref ref, String workspaceId) =>
    ref.watch(workspaceRepositoryProvider).watchWorkspace(workspaceId);

/// Available_Balance of a Workspace, with the low-balance state. The listener exists only while a screen shows it.
class CreditBalanceView {
  final int availableMicro;
  final bool low;
  const CreditBalanceView({required this.availableMicro, required this.low});
}

@riverpod
Stream<CreditBalanceView> creditBalance(Ref ref, String workspaceId) {
  final lowMicro = ref.watch(creditsConfigProvider.select((c) => c.lowBalanceMicro));
  return ref.watch(creditsRepositoryProvider).watchBalance(workspaceId).map((Balance? b) {
    final available = b?.availableMicro ?? 0;
    return CreditBalanceView(availableMicro: available, low: available <= lowMicro);
  });
}

/// The Active_Workspace for the workspace id in the current route (null on routes without one).
@riverpod
ActiveWorkspaceResolution? activeWorkspace(Ref ref, String? routedWorkspaceId) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return null;
  final ids = {for (final m in ref.watch(membershipsProvider).value ?? const <Membership>[]) m.workspaceId};
  final persisted = ref.watch(currentProfileProvider).value?.valueOrNull?.lastActiveWorkspaceId;
  return resolveActiveWorkspace(
    routed: routedWorkspaceId,
    persisted: persisted,
    memberships: ids,
    personalId: Workspace.personalId(uid),
  );
}
