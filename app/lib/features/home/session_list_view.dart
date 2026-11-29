import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart' show StatusKind;
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/core/sessions/session_list_logic.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart';
import 'package:dwino_ai/features/home/session_state_chip.dart';
import 'package:dwino_ai/features/home/session_time_label.dart';
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_open_guard.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/core/capability/tutor_unavailable.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:dwino_ai/features/models/model_setup_flow.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Shows the voice model setup before a session opens when the models are not ready (missing, downloading or not
/// checked yet), so the session starts with everything ready. A download or check already running in the background
/// shows its progress. Returns when the models are ready or the Student closed the sheet.
Future<void> ensureVoiceModelsReady(BuildContext context, WidgetRef ref) async {
  if (!voiceModelsNeedSetup(ref)) return;
  await showModelSetup(context, closeWhenReady: true);
}

/// Starts a session in [workspaceId] and opens it. Shared by the floating button and the empty state.
Future<void> startSession(
  BuildContext context,
  WidgetRef ref,
  String workspaceId,
) async {
  final t = context.tr;
  final unavailable = tutorUnavailableMessage(ref, t);
  if (unavailable != null)
    return showTutorUnavailableDialog(context, unavailable);
  await ensureVoiceModelsReady(context, ref);
  if (!context.mounted) return;
  final id = await ref
      .read(sessionStarterProvider.notifier)
      .start(workspaceId, title: t.home.newSessionTitle);
  if (!context.mounted) return;
  if (id == null) {
    Toast.show(context, t.home.createFailed, kind: StatusKind.danger);
    return;
  }
  await context.push(AppPaths.session(workspaceId, id));
  // The session changed while it was open, so the list is read again.
  ref.invalidate(sessionListProvider(workspaceId));
}

/// The floating New session button of the home screen. Shows progress while the session is being created.
class NewSessionButton extends ConsumerWidget {
  final String workspaceId;
  const NewSessionButton({super.key, required this.workspaceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final starting = ref.watch(sessionStarterProvider);
    final onPressed = starting
        ? null
        : () => startSession(context, ref, workspaceId);
    final spooky = context.isSpooky;
    final icon = starting
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: c.onBrand,
              backgroundColor: c.onBrand.withValues(alpha: 0.2),
            ),
          )
        : Icon(spooky ? Symbols.candle : Icons.add);
    if (spooky) {
      return SpookyFab(
        label: context.tr.home.newSession,
        icon: icon,
        onPressed: onPressed,
      );
    }
    return FloatingActionButton.extended(
      heroTag: null,
      backgroundColor: c.brand,
      foregroundColor: c.onBrand,
      onPressed: onPressed,
      icon: icon,
      label: Text(context.tr.home.newSession),
    );
  }
}

/// The Student's sessions: one row per session with thumbnail, title and last update, paged by 25.
class SessionListView extends ConsumerWidget {
  final String workspaceId;
  final SessionListState data;

  /// Shown above the first row and scrolled with the list, so a tall header at large text sizes never squeezes it.
  final Widget? header;
  const SessionListView({
    super.key,
    required this.workspaceId,
    required this.data,
    this.header,
  });

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    SessionItem item,
  ) async {
    final t = context.tr.home;
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => _RenameDialog(initial: item.title),
    );
    if (title == null || !context.mounted) return;
    final ok = await ref
        .read(sessionListProvider(workspaceId).notifier)
        .rename(item.id, title);
    if (!ok && context.mounted)
      Toast.show(context, t.renameFailed, kind: StatusKind.danger);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    SessionItem item,
  ) async {
    final t = context.tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: BoxConstraints(maxWidth: 560),
        title: DialogTitle(t.home.deleteTitle),
        content: Text(t.home.deleteMessage),
        actions: [
          TextAction(
            label: t.common.cancel,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          TextAction(
            label: t.home.delete,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await ref
        .read(sessionListProvider(workspaceId).notifier)
        .delete(item.id);
    if (!ok && context.mounted)
      Toast.show(context, t.home.deleteFailed, kind: StatusKind.danger);
  }

  ProcessingState _stateOf(WidgetRef ref, SessionItem item) =>
      processingStateOf(
        hasSummary: item.hasSummary,
        hasJob: ref.watch(sessionProcessingProvider).hasJob(item.id),
      );

  Future<void> _menu(
    BuildContext context,
    WidgetRef ref,
    SessionItem item,
    Offset position,
  ) async {
    final t = context.tr.home;
    final canProcess =
        item.hasTurn &&
        !item.needsUpdate &&
        !data.deleting.containsKey(item.id) &&
        processingStateOf(
              hasSummary: item.hasSummary,
              hasJob: ref.read(sessionProcessingProvider).hasJob(item.id),
            ) ==
            ProcessingState.unprocessed;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx,
        position.dy,
      ),
      items: [
        if (canProcess) PopupMenuItem(value: 'process', child: Text(t.process)),
        PopupMenuItem(value: 'rename', child: Text(t.rename)),
        PopupMenuItem(value: 'delete', child: Text(t.delete)),
      ],
    );
    if (!context.mounted) return;
    if (choice == 'process') {
      // The service shows the first-time dialog (through `awaitingIntro`) before the job starts.
      ref
          .read(sessionProcessingProvider.notifier)
          .process(
            workspaceId: workspaceId,
            sessionId: item.id,
            title: item.title,
          );
    } else if (choice == 'rename') {
      await _rename(context, ref, item);
    } else if (choice == 'delete') {
      await _delete(context, ref, item);
    }
  }

  Widget _row(bool spooky, int index, Widget row) =>
      spooky ? SpookyCard(index: index, child: row) : row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.home;
    final locale = LocaleSettings.currentLocale.languageTag;
    final now = DateTime.now();
    final spooky = context.isSpooky;
    return ListView(
      // Room at the end, so the floating New session button never covers the last row.
      padding: const EdgeInsets.only(
        bottom: DwinoSpacing.huge + DwinoSpacing.huge,
      ),
      children: [
        ?header,
        const SizedBox(height: DwinoSpacing.sm),
        for (final (index, item) in data.items.indexed)
          _row(
            spooky,
            index,
            GestureDetector(
              // The row and its menu button carry the semantics; the wrapper would add an unlabelled tap target.
              excludeFromSemantics: true,
              // Right click on web and macOS opens the same actions as the row menu.
              onSecondaryTapDown: (d) =>
                  _menu(context, ref, item, d.globalPosition),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.xs),
                child: ListRow(
                  key: ValueKey(item.id),
                  leading: _Thumbnail(item),
                  title: item.title.isEmpty ? t.untitled : item.title,
                  subtitle: data.deleting.containsKey(item.id)
                      ? t.deleting(count: data.deleting[item.id]!)
                      : item.needsUpdate
                      ? t.needsUpdate
                      : item.updatedAt == null
                      ? null
                      : formatSessionTime(
                          item.updatedAt!,
                          now,
                          context.tr,
                          locale,
                        ),
                  badge:
                      item.hasTurn &&
                          !item.needsUpdate &&
                          !data.deleting.containsKey(item.id)
                      ? SessionStateChip(state: _stateOf(ref, item))
                      : null,
                  onTap: data.deleting.containsKey(item.id)
                      ? null
                      : () async {
                          final unavailable = tutorUnavailableMessage(
                            ref,
                            context.tr,
                          );
                          if (unavailable != null)
                            return showTutorUnavailableDialog(
                              context,
                              unavailable,
                            );
                          Future<void> open() async {
                            await ensureVoiceModelsReady(context, ref);
                            if (!context.mounted) return;
                            await context.push(
                              AppPaths.session(workspaceId, item.id),
                            );
                            ref.invalidate(sessionListProvider(workspaceId));
                          }

                          // A session being processed shows the dialog instead of opening (Requirement 55.16).
                          final guard = ref.read(sessionOpenGuardProvider);
                          if (guard.isBlocked(item.id)) {
                            return guard.prompt(
                              item.id,
                              open: open,
                              context: context,
                            );
                          }
                          await open();
                        },
                  trailing: data.deleting.containsKey(item.id)
                      ? const ProgressRing(size: 24)
                      : Builder(
                          builder: (ctx) => IconAction(
                            icon: Icons.more_vert,
                            tooltip: t.sessionActions,
                            onPressed: () {
                              final box = ctx.findRenderObject()! as RenderBox;
                              final position = box.localToGlobal(
                                box.size.bottomLeft(Offset.zero),
                              );
                              _menu(context, ref, item, position);
                            },
                          ),
                        ),
                ),
              ),
            ),
          ),
        if (data.hasMore)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.lg),
            child: Center(
              child: data.loadingMore
                  ? const ProgressRing(size: 24)
                  : TextAction(
                      label: t.loadMore,
                      onPressed: () => ref
                          .read(sessionListProvider(workspaceId).notifier)
                          .loadMore(),
                    ),
            ),
          ),
      ],
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final SessionItem item;
  const _Thumbnail(this.item);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(DwinoRadius.sm),
      child: SizedBox(
        width: 56,
        height: 42,
        child: item.thumbnail == null
            ? ColoredBox(
                color: c.surfaceSunken,
                child: Icon(Symbols.draw, color: c.textSecondary, size: 20),
              )
            : ExcludeSemantics(
                child: Image.memory(
                  item.thumbnail!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  final String initial;
  const _RenameDialog({required this.initial});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final clean = validSessionTitle(_controller.text);
    if (clean == null) return setState(() => _invalid = true);
    Navigator.pop(context, clean);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    return AlertDialog(
      constraints: BoxConstraints(maxWidth: 560),
      title: DialogTitle(t.home.renameTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 120,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          labelText: t.home.renameLabel,
          errorText: _invalid ? t.home.renameInvalid : null,
        ),
      ),
      actions: [
        TextAction(
          label: t.common.cancel,
          onPressed: () => Navigator.pop(context),
        ),
        TextAction(label: t.home.rename, onPressed: _save),
      ],
    );
  }
}
