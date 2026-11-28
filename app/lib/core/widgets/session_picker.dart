// The picker of processed sessions, shared by the Quiz past-session source and the True_False_Game subject
// (Requirement 42.13). It lists the Student's sessions that have a summary and shows the start of the chosen one.
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProcessedSessionPicker extends ConsumerWidget {
  final String workspaceId;

  /// The chosen session, or null.
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  /// The text above the list, for example "Choose a session".
  final String? label;

  /// Shows a button that clears the choice, for screens where the choice is optional.
  final bool clearable;

  const ProcessedSessionPicker({
    super.key,
    required this.workspaceId,
    required this.selectedId,
    required this.onChanged,
    this.enabled = true,
    this.label,
    this.clearable = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.core.widgets.sessionPicker;
    final sessions = ref.watch(sessionListProvider(workspaceId));
    return sessions.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => StatusBanner(kind: StatusKind.danger, message: t.failed),
      data: (data) {
        final items = [
          for (final s in data.items)
            if (s.hasSummary && !s.needsUpdate) s,
        ];
        if (items.isEmpty) return Text(t.none);
        final id = selectedId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownMenu<String>(
              // A new key when the choice is cleared from outside, so the field shows it.
              key: ValueKey(id),
              initialSelection: id,
              label: Text(label ?? t.pick),
              expandedInsets: EdgeInsets.zero,
              enabled: enabled,
              requestFocusOnTap: false,
              dropdownMenuEntries: [for (final s in items) DropdownMenuEntry(value: s.id, label: s.title)],
              onSelected: onChanged,
            ),
            if (id != null) ...[
              const SizedBox(height: DwinoSpacing.sm),
              ref
                  .watch(pastSummaryProvider(id))
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => StatusBanner(kind: StatusKind.danger, message: t.failed),
                    data: (summary) => summary == null
                        ? StatusBanner(message: t.noSummary)
                        : Text(summary.text, maxLines: 4, overflow: TextOverflow.ellipsis),
                  ),
              if (clearable)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextAction(label: t.clear, onPressed: enabled ? () => onChanged(null) : null),
                ),
            ],
          ],
        );
      },
    );
  }
}
