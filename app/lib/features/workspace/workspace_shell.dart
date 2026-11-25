import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/credit_format.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/app_scaffold.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:dwino_ai/core/widgets/states.dart' show StatusKind;
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/core/widgets/workspace_switcher.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/features/workspace/workspace_resolution.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Shell of every workspace-bound screen: navigation and the switcher, which shows the paying Workspace with its
/// Available_Balance (Requirements 7.5, 13.1).
class WorkspaceShell extends ConsumerStatefulWidget {
  final String workspaceId;
  final String location;
  final Widget child;

  /// Floats over the screen, for example New session on the home tab.
  final Widget? floatingAction;
  const WorkspaceShell({
    super.key,
    required this.workspaceId,
    required this.location,
    required this.child,
    this.floatingAction,
  });

  @override
  ConsumerState<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends ConsumerState<WorkspaceShell> {
  bool _noticeShown = false;

  static const _tabs = ['home', 'search', 'credits'];

  int get _selected {
    final rest = widget.location.split('/');
    final index = rest.length > 3 ? _tabs.indexOf(rest[3]) : 0;
    return index < 0 ? 0 : index;
  }

  /// A persisted workspace whose Membership ended falls back to the Personal_Workspace with a notice, and the
  /// choice is overwritten once (Requirement 7.8).
  void _checkFallback(String uid) {
    if (_noticeShown) return;
    final resolution = ref.read(activeWorkspaceProvider(null));
    final memberships = ref.read(membershipsProvider);
    if (resolution == null || !memberships.hasValue || !resolution.fellBackWithNotice) return;
    _noticeShown = true;
    Toast.show(context, context.tr.system.workspaceFallbackNotice, afterFrame: true);
    ref.read(profileRepositoryProvider).update(uid, lastActiveWorkspaceId: resolution.workspaceId);
  }

  Future<void> _switchTo(String uid, String workspaceId) async {
    if (workspaceId == widget.workspaceId) return;
    context.go(switchWorkspacePath(widget.location, workspaceId));
    // Persist once per switch; the shell never writes on plain navigation.
    await ref.read(profileRepositoryProvider).update(uid, lastActiveWorkspaceId: workspaceId);
  }

  /// The balance chip opens the credit request form while the Workspace has no credits and a request can be sent
  /// (Requirement 53.3), otherwise the credits screen.
  void _openCredits() {
    final inputs = ref.read(creditRequestInputsProvider(widget.workspaceId));
    if (inputs != null && inputs.availableMicro <= 0 && CreditRequestPolicy.canSubmit(inputs)) {
      showCreditRequestForm(context, widget.workspaceId);
    } else {
      context.go(AppPaths.credits(widget.workspaceId));
    }
  }

  void _announce(Set<Feature> features) {
    if (features.isEmpty) return;
    final t = context.tr.capability;
    for (final feature in features) {
      Toast.show(
        context,
        switch (feature) {
          Feature.vad => t.fallbackVad,
          Feature.turnDetector => t.fallbackTurnDetector,
          Feature.localTts => t.fallbackLocalTts,
          Feature.videoEncoder => t.fallbackVideoEncoder,
          Feature.retrieval || Feature.hybrid => '',
        },
        kind: StatusKind.info,
        afterFrame: true,
      );
    }
    ref.read(capabilityControllerProvider.notifier).markAnnounced(features);
  }

  WorkspaceOption _option(String id, String uid) {
    final ws = ref.watch(workspaceProvider(id)).value;
    final balance = ref.watch(creditBalanceProvider(id)).value;
    return WorkspaceOption(
      id: id,
      name: ws?.name ?? '',
      isPersonal:
          (ws?.type ?? (id == Workspace.personalId(uid) ? WorkspaceType.personal : WorkspaceType.teacher)) ==
          WorkspaceType.personal,
      balanceLabel: balance == null
          ? '–'
          : formatCredits(balance.availableMicro, locale: LocaleSettings.currentLocale.languageTag),
      lowBalance: balance?.low ?? false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const SizedBox.shrink();
    _checkFallback(uid);
    // A feature whose fallback was selected is announced once per run (Requirement 32.13).
    ref.listen(capabilityControllerProvider.select((s) => s.unannounced), (_, features) => _announce(features));
    final ids = <String>{
      Workspace.personalId(uid),
      for (final m in ref.watch(membershipsProvider).value ?? const []) m.workspaceId,
    };
    final active = _option(widget.workspaceId, uid);
    final t = context.tr.nav;
    Widget switcher({required bool compact, bool stacked = false}) => WorkspaceSwitcher(
      active: active,
      options: [for (final id in ids) id == widget.workspaceId ? active : _option(id, uid)],
      onSelected: (o) => _switchTo(uid, o.id),
      onOpenCredits: () => _openCredits(),
      compact: compact,
      stacked: stacked,
    );
    return AppScaffold(
      selectedIndex: _selected,
      onDestinationSelected: (i) => context.go('/w/${widget.workspaceId}/${_tabs[i]}'),
      destinations: [
        AppDestination(icon: Icons.home_outlined, selectedIcon: Icons.home, label: t.home),
        AppDestination(icon: Icons.search_outlined, selectedIcon: Icons.search, label: t.search),
        AppDestination(icon: Icons.bolt_outlined, selectedIcon: Icons.bolt, label: t.credits),
      ],
      header: switcher(compact: false),
      panelFooter: (expanded) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switcher(compact: !expanded, stacked: expanded),
          const SizedBox(height: DwinoSpacing.sm),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: expanded ? DwinoSpacing.sm : 0),
            child: const NavigationThemeButton(),
          ),
        ],
      ),
      panelActions: [
        AppNavAction(icon: Icons.settings_outlined, label: t.settings, onPressed: () => context.go(AppPaths.settings)),
      ],
      // New session floats over the session list of the home tab.
      floatingAction: widget.floatingAction,
      body: widget.child,
    );
  }
}

/// Session start rule exposed to screens (Property 56).
bool canStartSessionIn(Workspace? workspace) =>
    workspace != null && canStartSession(type: workspace.type, hasAssignmentForStudent: false);
