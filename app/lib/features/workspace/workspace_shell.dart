import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/credit_format.dart';
import 'package:dwino_ai/core/design/spooky/spooky_nav.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/app_scaffold.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:dwino_ai/core/widgets/states.dart' show StatusKind;
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/core/widgets/workspace_switcher.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/features/session/processing/processing_status_bar.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/core/sessions/workspace_resolution.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Shell of every workspace-bound screen: navigation and the switcher, which shows the paying Workspace with its
/// Available_Balance (Requirements 7.5, 13.1).
class WorkspaceShell extends ConsumerStatefulWidget {
  /// The workspace of the route. Null on Settings, which is not bound to a workspace: the shell then shows the
  /// Active_Workspace.
  final String? workspaceId;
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

  /// Settings follows the workspace tabs in the navigation.
  static const _settingsIndex = 3;

  bool get _onSettings => widget.location.startsWith(AppPaths.settings);

  int get _selected {
    if (_onSettings) return _settingsIndex;
    final rest = widget.location.split('/');
    final index = rest.length > 3 ? _tabs.indexOf(rest[3]) : 0;
    return index < 0 ? 0 : index;
  }

  /// The workspace the shell shows: the routed one, or the Active_Workspace on Settings.
  String _workspaceId(String uid) =>
      widget.workspaceId ?? ref.watch(activeWorkspaceProvider(null))?.workspaceId ?? Workspace.personalId(uid);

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

  Future<void> _switchTo(String uid, String current, String workspaceId) async {
    if (workspaceId == current) return;
    // Settings stays open; the persisted choice below makes the shell show the new workspace.
    if (!_onSettings) context.go(switchWorkspacePath(widget.location, workspaceId));
    // Persist once per switch; the shell never writes on plain navigation.
    await ref.read(profileRepositoryProvider).update(uid, lastActiveWorkspaceId: workspaceId);
  }

  /// The balance chip opens the credit request form while the Workspace has no credits and a request can be sent
  /// (Requirement 53.3), otherwise the credits screen.
  void _openCredits(String workspaceId) {
    final inputs = ref.read(creditRequestInputsProvider(workspaceId));
    if (inputs != null && inputs.availableMicro <= 0 && CreditRequestPolicy.canSubmit(inputs)) {
      showCreditRequestForm(context, workspaceId);
    } else {
      context.go(AppPaths.credits(workspaceId));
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
    final workspaceId = _workspaceId(uid);
    final active = _option(workspaceId, uid);
    final t = context.tr.nav;
    Widget switcher({required bool compact, bool stacked = false}) => WorkspaceSwitcher(
      active: active,
      options: [for (final id in ids) id == workspaceId ? active : _option(id, uid)],
      onSelected: (o) => _switchTo(uid, workspaceId, o.id),
      onOpenCredits: () => _openCredits(workspaceId),
      compact: compact,
      stacked: stacked,
    );
    return AppScaffold(
      statusBar: const ProcessingStatusBar(),
      selectedIndex: _selected,
      onDestinationSelected: (i) => context.go(i == _settingsIndex ? AppPaths.settings : '/w/$workspaceId/${_tabs[i]}'),
      destinations: [
        AppDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          spookyGlyph: SpookyGlyphKind.house,
          label: t.home,
        ),
        AppDestination(
          icon: Icons.search_outlined,
          selectedIcon: Icons.search,
          spookyGlyph: SpookyGlyphKind.eye,
          label: t.search,
        ),
        AppDestination(
          icon: Icons.bolt_outlined,
          selectedIcon: Icons.bolt,
          spookyGlyph: SpookyGlyphKind.flame,
          label: t.credits,
        ),
        AppDestination(
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
          spookyGlyph: SpookyGlyphKind.flask,
          label: t.settings,
        ),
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
      // New session floats over the session list of the home tab.
      floatingAction: widget.floatingAction,
      // The spooky backdrop fills the whole page body of the home tab, beyond the centred content.
      backdrop: widget.location.endsWith('/home'),
      body: widget.child,
    );
  }
}

/// Session start rule exposed to screens (Property 56).
bool canStartSessionIn(Workspace? workspace) =>
    workspace != null && canStartSession(type: workspace.type, hasAssignmentForStudent: false);
