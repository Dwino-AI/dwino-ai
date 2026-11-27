import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/credits/credit_view_logic.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/features/credits/credits_providers.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Balance, credit request, spending summary, the explained unavailable top-up and the ledger history.
class CreditsPage extends ConsumerWidget {
  final String workspaceId;
  const CreditsPage({super.key, required this.workspaceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.credits;
    final theme = Theme.of(context);
    final balance = ref.watch(creditBalanceProvider(workspaceId)).value;
    final lowMicro = ref.watch(creditsConfigProvider).lowBalanceMicro;
    final ledger = ref.watch(ledgerListProvider(workspaceId));
    final state = balance == null ? null : balanceState(balance.availableMicro, lowMicro);
    final days = groupByDay(ledger.entries, DateTime.now());
    final locale = LocaleSettings.currentLocale.languageTag;
    return ListView(
      // Spooky cards bring their own side margin.
      padding: context.isSpooky
          ? const EdgeInsets.symmetric(vertical: DwinoSpacing.lg)
          : const EdgeInsets.all(DwinoSpacing.lg),
      children: [
        _Section(
          index: 0,
          title: t.available,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                balance == null ? '–' : t.creditsAmount(amount: balanceText(balance.availableMicro)),
                style: theme.textTheme.headlineMedium
                    ?.merge(context.tokens.numeric)
                    .copyWith(color: context.isSpooky ? context.colors.brand : null),
              ),
              if (state == BalanceState.low) ...[
                const SizedBox(height: DwinoSpacing.md),
                StatusBanner(
                  kind: StatusKind.warning,
                  message: t.low(amount: balanceText(balance!.availableMicro)),
                ),
              ],
              if (state == BalanceState.exhausted) ...[
                const SizedBox(height: DwinoSpacing.md),
                StatusBanner(kind: StatusKind.warning, message: t.exhausted),
              ],
              const SizedBox(height: DwinoSpacing.md),
              CreditRequestStatusView(workspaceId: workspaceId),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        // Top-up is never offered before a payment provider exists (Requirements 10.10, 52.15).
        _Section(
          index: 1,
          padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.sm),
          child: ListRow(
            leading: const Icon(Icons.shopping_bag_outlined),
            title: t.topUpTitle,
            subtitle: t.topUpUnavailable,
            trailing: const Icon(Icons.lock_outline),
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        _SpendingCard(workspaceId: workspaceId),
        const SizedBox(height: DwinoSpacing.lg),
        _Section(
          index: 2,
          title: t.historyTitle,
          padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ledger.started && !ledger.loading && ledger.entries.isEmpty && !ledger.failed)
                Padding(padding: const EdgeInsets.all(DwinoSpacing.lg), child: Text(t.historyEmpty)),
              for (final day in days) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, DwinoSpacing.md, DwinoSpacing.lg, 0),
                  child: Semantics(
                    header: true,
                    child: Text(
                      '${DateFormat.yMMMEd(locale).format(day.day)} · ${_signed(day.netMicro)}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ),
                for (final e in day.entries) _LedgerRow(entry: e),
              ],
              if (ledger.loading) const SkeletonList(itemCount: 3),
              if (ledger.failed)
                ErrorState(
                  message: t.loadFailed,
                  onRetry: () => ref.read(ledgerListProvider(workspaceId).notifier).loadMore(),
                ),
              if (ledger.started && ledger.hasMore && !ledger.loading && !ledger.failed)
                Center(
                  child: TextAction(
                    label: t.loadMore,
                    onPressed: () => ref.read(ledgerListProvider(workspaceId).notifier).loadMore(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A [SectionCard] in the Standard style, a torn [SpookyCard] with a [SpookyHeading] in the Spooky style.
class _Section extends StatelessWidget {
  final int index;
  final String? title;
  final EdgeInsetsGeometry padding;
  final Widget child;
  const _Section({
    required this.index,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(DwinoSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    if (!context.isSpooky) return SectionCard(title: title, padding: padding, child: child);
    return SpookyCard(
      index: index,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Semantics(header: true, child: SpookyHeading(title!, style: Theme.of(context).textTheme.titleMedium)),
              const SizedBox(height: DwinoSpacing.md),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

String _signed(int micro) => micro >= 0 ? '+${balanceText(micro)}' : '−${costText(-micro)}';

class _LedgerRow extends StatelessWidget {
  final LedgerEntry entry;
  const _LedgerRow({required this.entry});
  @override
  Widget build(BuildContext context) {
    final at = entry.createdAt?.toLocal();
    final locale = LocaleSettings.currentLocale.languageTag;
    return ListRow(
      leading: Icon(entry.amountMicro >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline),
      title: creditReasonLabel(context.tr, entry.reason),
      subtitle: at == null ? null : DateFormat.jm(locale).format(at),
      trailing: Text(_signed(entry.amountMicro), style: context.tokens.numeric),
    );
  }
}

class _SpendingCard extends ConsumerWidget {
  final String workspaceId;
  const _SpendingCard({required this.workspaceId});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.credits;
    final summary = ref.watch(spendingProvider(workspaceId));
    return _Section(
      index: 3,
      title: t.spendingTitle,
      child: summary.when(
        loading: () => const SkeletonList(itemCount: 2),
        error: (_, _) => Text(t.loadFailed),
        data: (s) {
          final periods = [(t.today, s.today), (t.thisWeek, s.week), (t.thisMonth, s.month)];
          if (s.month.totalMicro == 0 && s.week.totalMicro == 0) return Text(t.noSpending);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, p) in periods)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(label),
                  trailing: Text(costText(p.totalMicro), style: context.tokens.numeric),
                  children: [
                    if (p.byReason.isNotEmpty)
                      _Breakdown(
                        title: t.byReason,
                        rows: [for (final e in p.byReason.entries) (creditReasonLabel(context.tr, e.key), e.value)],
                      ),
                    if (p.bySession.isNotEmpty)
                      _Breakdown(
                        title: t.bySession,
                        rows: [
                          for (final e in p.bySession.entries)
                            (
                              e.key.isEmpty
                                  ? t.outsideSessions
                                  : ref.watch(sessionTitleProvider(e.key)).value ??
                                        t.sessionLabel(id: e.key.substring(0, e.key.length.clamp(0, 6))),
                              e.value,
                            ),
                        ],
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  final String title;
  final List<(String, int)> rows;
  const _Breakdown({required this.title, required this.rows});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: DwinoSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelMedium),
        for (final (label, micro) in rows)
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(costText(micro), style: context.tokens.numeric),
            ],
          ),
      ],
    ),
  );
}
