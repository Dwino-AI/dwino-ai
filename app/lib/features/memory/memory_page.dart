// View and clear the Student_Memory (Requirement 26.5, 26.7, 6.8).
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/memory/memory_providers.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

class MemoryPage extends ConsumerWidget {
  final String workspaceId;
  const MemoryPage({super.key, required this.workspaceId});

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final t = context.tr;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.account.clearMemoryTitle),
        content: Text(t.account.clearMemoryMessage),
        actions: [
          TextAction(label: t.common.cancel, onPressed: () => Navigator.pop(ctx, false)),
          TextAction(label: t.account.clear, onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(memoryRepositoryProvider).clear(uid);
      if (context.mounted) Toast.show(context, t.account.memoryCleared, kind: StatusKind.success);
    } catch (_) {
      if (context.mounted) Toast.show(context, t.errors.unknown, kind: StatusKind.danger);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.memory;
    final uid = ref.watch(currentUidProvider);
    final workspace = ref.watch(workspaceProvider(workspaceId)).value;
    if (workspace != null && workspace.type != WorkspaceType.personal && uid != null) {
      return EmptyState(
        icon: Symbols.psychology,
        message: t.personalOnly,
        actionLabel: t.openPersonal,
        onAction: () => context.go(AppPaths.memory('p-$uid')),
      );
    }
    final memory = ref.watch(studentMemoryProvider);
    return ContentFrame(
      child: ListView(
        padding: const EdgeInsets.all(DwinoSpacing.lg),
        children: [
          Semantics(header: true, child: Text(t.title, style: Theme.of(context).textTheme.headlineSmall)),
          const SizedBox(height: DwinoSpacing.sm),
          Text(t.explanation, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: DwinoSpacing.xl),
          switch (memory) {
            AsyncError() => ErrorState(message: t.loadFailed, onRetry: () => ref.invalidate(studentMemoryProvider)),
            AsyncData(:final value) when value == null || value.text.trim().isEmpty => EmptyState(
              icon: Symbols.psychology,
              message: t.empty,
            ),
            AsyncData(:final value) => SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(value!.text, style: Theme.of(context).textTheme.bodyLarge),
                  if (value.updatedAt != null) ...[
                    const SizedBox(height: DwinoSpacing.md),
                    Text(
                      t.updated(date: DateFormat.yMMMd(LocaleSettings.currentLocale.languageTag).format(value.updatedAt!.toLocal())),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: DwinoSpacing.lg),
                  SecondaryButton(label: t.clear, icon: Symbols.delete, onPressed: () => _clear(context, ref)),
                ],
              ),
            ),
            _ => const SkeletonList(itemCount: 1),
          },
        ],
      ),
    );
  }
}
