// View, edit and clear the Student_Memory (Requirement 26.5, 26.7, 6.8). It lives in Settings, so it never takes
// the Student out of a running session.
import 'dart:async';

import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/settings/memory_providers.dart';
import 'package:dwino_ai/features/tutor/ai/text_edits.dart' show kMaxMemoryChars;
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

class MemorySettings extends ConsumerStatefulWidget {
  const MemorySettings({super.key});

  @override
  ConsumerState<MemorySettings> createState() => _MemorySettingsState();
}

class _MemorySettingsState extends ConsumerState<MemorySettings> {
  final TextEditingController _text = TextEditingController();

  /// The text last read from the store. While the field still shows it, a newer stored text (for example the Tutor
  /// editing the note on another device) replaces it; once the Student types, the field is left alone.
  String _loaded = '';

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Called from build with each stored value; the field is changed after the frame, never during a build.
  void _onStored(StudentMemory? memory) {
    final stored = memory?.text ?? '';
    if (stored == _loaded) return;
    final untouched = _text.text == _loaded;
    _loaded = stored;
    if (!untouched) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _text.text != _loaded) _text.text = _loaded;
    });
  }

  bool get _changed => _text.text.trim() != _loaded.trim();

  void _save() {
    final t = context.tr;
    final uid = ref.read(currentUidProvider);
    final text = _text.text.trim();
    if (uid == null || text.length > kMaxMemoryChars) return;
    if (text.isEmpty) {
      unawaited(_clear());
      return;
    }
    _loaded = text;
    _text.text = text;
    // Not awaited: offline, the write is in the local cache at once but completes only when the server has it.
    unawaited(
      ref.read(memoryRepositoryProvider).save(uid, text).catchError((Object _) {
        if (mounted) Toast.show(context, t.memory.saveFailed, kind: StatusKind.danger);
      }),
    );
    Toast.show(context, t.memory.saved, kind: StatusKind.success);
  }

  Future<void> _clear() async {
    final t = context.tr;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
      constraints: BoxConstraints(maxWidth: 560),
        title: DialogTitle(t.account.clearMemoryTitle),
        content: Text(t.account.clearMemoryMessage),
        actions: [
          TextAction(label: t.common.cancel, onPressed: () => Navigator.pop(ctx, false)),
          TextAction(label: t.account.clear, onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _loaded = '';
    _text.clear();
    unawaited(
      ref.read(memoryRepositoryProvider).clear(uid).catchError((Object _) {
        if (mounted) Toast.show(context, t.errors.unknown, kind: StatusKind.danger);
      }),
    );
    Toast.show(context, t.account.memoryCleared, kind: StatusKind.success);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.memory;
    final theme = Theme.of(context);
    final memory = ref.watch(studentMemoryProvider);
    if (memory case AsyncData(:final value)) _onStored(value);
    final updatedAt = memory.value?.updatedAt;
    final tooLong = _text.text.trim().length > kMaxMemoryChars;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.explanation, style: theme.textTheme.bodyMedium),
        const SizedBox(height: DwinoSpacing.lg),
        switch (memory) {
          AsyncError() when memory.value == null => ErrorState(
            message: t.loadFailed,
            onRetry: () => ref.invalidate(studentMemoryProvider),
          ),
          AsyncLoading() when memory.value == null => const SkeletonList(itemCount: 1),
          _ => SectionCard(
            spookyIndex: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _text,
                  minLines: 5,
                  maxLines: 14,
                  maxLength: kMaxMemoryChars,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: t.title,
                    hintText: t.empty,
                    alignLabelWithHint: true,
                    errorText: tooLong ? t.tooLong(limit: kMaxMemoryChars) : null,
                  ),
                ),
                if (updatedAt != null) ...[
                  const SizedBox(height: DwinoSpacing.xs),
                  Text(
                    t.updated(
                      date: DateFormat.yMMMd(LocaleSettings.currentLocale.languageTag).format(updatedAt.toLocal()),
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: DwinoSpacing.lg),
                Wrap(
                  spacing: DwinoSpacing.md,
                  runSpacing: DwinoSpacing.sm,
                  children: [
                    PrimaryButton(label: t.save, icon: Symbols.check, onPressed: _changed && !tooLong ? _save : null),
                    if (_changed) TextAction(label: t.discard, onPressed: () => _text.text = _loaded),
                    if (_loaded.isNotEmpty)
                      SecondaryButton(label: t.clear, icon: Symbols.delete, onPressed: () => unawaited(_clear())),
                  ],
                ),
              ],
            ),
          ),
        },
      ],
    );
  }
}
