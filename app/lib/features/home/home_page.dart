import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/features/companion/companion_widgets.dart'
    show CompanionToolsBar;
import 'package:go_router/go_router.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/credits/credit_view_logic.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/features/home/session_list_view.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart'
    show ProcessingJob;
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Session list of the Active_Workspace with New Session. When it is empty it shows the empty state, which offers the credit request while the Workspace has no credits (Requirement 53.3), and opens the
/// request dialog once after onboarding (Requirement 53.2).
class HomePage extends ConsumerStatefulWidget {
  final String workspaceId;
  const HomePage({super.key, required this.workspaceId});
  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _dialogScheduled = false;

  void _maybeOfferRequest(CreditRequestInputs? inputs) {
    if (_dialogScheduled || inputs == null) return;
    final shown = ref.read(creditRequestDialogShownProvider);
    if (!CreditRequestPolicy.offerAfterOnboarding(
      inputs,
      alreadyShown: shown,
    )) {
      return;
    }
    _dialogScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(creditRequestDialogShownProvider.notifier).markShown();
      if (mounted) await showCreditRequestForm(context, widget.workspaceId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final inputs = ref.watch(creditRequestInputsProvider(widget.workspaceId));
    _maybeOfferRequest(inputs);
    final balance = ref.watch(creditBalanceProvider(widget.workspaceId)).value;
    final low = ref.watch(creditsConfigProvider).lowBalanceMicro;
    final state = balance == null
        ? null
        : balanceState(balance.availableMicro, low);
    final entry = inputs == null
        ? CreditRequestEntry.hidden
        : CreditRequestPolicy.entry(inputs);
    final t = context.tr;
    final spooky = context.isSpooky;
    final sessions = ref.watch(sessionListProvider(widget.workspaceId));
    // A job of this workspace that ends (done or failed) changed its session, so the list is read again and the
    // state chip shows the stored result instead of falling back to "not processed".
    ref.listen(sessionProcessingProvider, (previous, next) {
      final ended = (previous?.jobs ?? const <ProcessingJob>[]).any(
        (j) => j.workspaceId == widget.workspaceId && !next.hasJob(j.sessionId),
      );
      if (ended) ref.invalidate(sessionListProvider(widget.workspaceId));
    });
    final offerForm =
        entry == CreditRequestEntry.available ||
        entry == CreditRequestEntry.rejected ||
        entry == CreditRequestEntry.approved;
    // The banners, tools and section label scroll with the sessions, so at large text sizes they never take the
    // whole screen (Requirement 37).
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state == BalanceState.low)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.lg),
            child: StatusBanner(
              kind: StatusKind.warning,
              message: t.credits.low(
                amount: balanceText(balance!.availableMicro),
              ),
            ),
          ),
        if (state == BalanceState.exhausted &&
            !offerForm &&
            entry != CreditRequestEntry.hidden)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.lg),
            child: CreditRequestStatusView(workspaceId: widget.workspaceId),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DwinoSpacing.lg,
            DwinoSpacing.lg,
            DwinoSpacing.lg,
            0,
          ),
          child: CompanionToolsBar(
            onOpen: (tool) =>
                context.go(AppPaths.tool(widget.workspaceId, tool.name)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DwinoSpacing.lg,
            DwinoSpacing.sm,
            DwinoSpacing.lg,
            0,
          ),
          child: Text(
            t.companion.moreGamesSoon,
            key: const ValueKey('home-more-games-note'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.colors.textSecondary,
              fontStyle: spooky ? FontStyle.italic : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DwinoSpacing.lg,
            DwinoSpacing.lg,
            DwinoSpacing.lg,
            0,
          ),
          child: Semantics(
            header: true,
            child: spooky
                ? SpookyHeading(t.home.sessionsLabel)
                : Text(
                    t.home.sessionsLabel,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
          ),
        ),
      ],
    );
    final list = sessions.whenOrNull(
      data: (data) => data.items.isEmpty
          ? null
          : SessionListView(
              workspaceId: widget.workspaceId,
              data: data,
              header: header,
            ),
    );
    if (list != null) return list;
    final Widget body = sessions.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(DwinoSpacing.lg),
        child: SkeletonList(),
      ),
      error: (_, _) => ErrorState(
        message: t.home.loadFailed,
        onRetry: () => ref.invalidate(sessionListProvider(widget.workspaceId)),
      ),
      data: (_) => Center(
        child: state == BalanceState.exhausted && offerForm
            ? _empty(
                spooky,
                icon: Icons.bolt_outlined,
                spookyIcon: Symbols.local_fire_department,
                message: t.home.noCredits,
                actionLabel: t.credits.request.open,
                onAction: () =>
                    showCreditRequestForm(context, widget.workspaceId),
              )
            : _empty(
                spooky,
                icon: Icons.draw_outlined,
                spookyIcon: Symbols.skeleton,
                message: t.home.emptyMessage,
                actionLabel: t.home.newSession,
                onAction: () => startSession(context, ref, widget.workspaceId),
              ),
      ),
    );
    final scroll = CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverFillRemaining(hasScrollBody: false, child: body),
      ],
    );
    return scroll;
  }

  Widget _empty(
    bool spooky, {
    required IconData icon,
    required IconData spookyIcon,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) => spooky
      ? SpookyEmptyState(
          icon: spookyIcon,
          message: message,
          actionLabel: actionLabel,
          onAction: onAction,
        )
      : EmptyState(
          icon: icon,
          message: message,
          actionLabel: actionLabel,
          onAction: onAction,
        );
}
