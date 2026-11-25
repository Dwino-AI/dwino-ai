import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/credit_chip.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Display data of one workspace in the switcher. Built from memberships and balances (task 8).
class WorkspaceOption {
  final String id;
  final String name;
  final bool isPersonal;
  final String balanceLabel;
  final bool lowBalance;

  const WorkspaceOption({
    required this.id,
    required this.name,
    required this.isPersonal,
    required this.balanceLabel,
    this.lowBalance = false,
  });
}

/// Shows the Active_Workspace (name, type, balance) and lets the user switch to another one.
class WorkspaceSwitcher extends StatelessWidget {
  final WorkspaceOption active;
  final List<WorkspaceOption> options;
  final ValueChanged<WorkspaceOption> onSelected;
  final VoidCallback? onOpenCredits;

  const WorkspaceSwitcher({
    super.key,
    required this.active,
    required this.options,
    required this.onSelected,
    this.onOpenCredits,
    this.compact = false,
    this.stacked = false,
  });

  /// The balance under the name instead of beside it, for the expanded navigation panel.
  final bool stacked;

  /// Icon and balance only, for the folded navigation panel.
  final bool compact;

  String _type(BuildContext context, WorkspaceOption o) =>
      o.isPersonal ? context.tr.common.personalWorkspace : context.tr.common.teacherWorkspace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final switcher = PopupMenuButton<WorkspaceOption>(
      tooltip: context.tr.common.workspaceSwitcher,
      enabled: options.length > 1,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      itemBuilder: (ctx) => [
        for (final o in options)
          PopupMenuItem<WorkspaceOption>(
            value: o,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(o.isPersonal ? Icons.person_outline : Icons.school_outlined),
              title: Text(o.name),
              subtitle: Text('${_type(ctx, o)} · ${o.balanceLabel}'),
              trailing: o.id == active.id ? Icon(Icons.check, color: c.brandText) : null,
            ),
          ),
      ],
      child: compact
          ? SizedBox(
              height: DwinoLayout.minTarget,
              child: Center(
                child: Icon(active.isPersonal ? Icons.person_outline : Icons.school_outlined, color: c.textSecondary),
              ),
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: DwinoLayout.minTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(active.isPersonal ? Icons.person_outline : Icons.school_outlined, color: c.textSecondary),
                    const SizedBox(width: DwinoSpacing.sm),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(active.name, style: theme.textTheme.labelLarge, overflow: TextOverflow.ellipsis),
                          Text(_type(context, active), style: theme.textTheme.labelSmall),
                        ],
                      ),
                    ),
                    if (options.length > 1) Icon(Icons.expand_more, color: c.textSecondary),
                  ],
                ),
              ),
            ),
    );
    if (compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          switcher,
          const SizedBox(height: DwinoSpacing.xs),
          CreditChip(balanceLabel: active.balanceLabel, low: active.lowBalance, onTap: onOpenCredits, compact: true),
        ],
      );
    }
    if (stacked) {
      // The chip spans the panel, like the theme button under it.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: AlignmentDirectional.centerStart, child: switcher),
          const SizedBox(height: DwinoSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm),
            child: CreditChip(
              balanceLabel: active.balanceLabel,
              low: active.lowBalance,
              onTap: onOpenCredits,
              expand: true,
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: switcher),
        const SizedBox(width: DwinoSpacing.md),
        CreditChip(balanceLabel: active.balanceLabel, low: active.lowBalance, onTap: onOpenCredits),
      ],
    );
  }
}
