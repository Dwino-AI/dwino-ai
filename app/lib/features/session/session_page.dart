import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/capability/tutor_unavailable.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/session/session_open_controller.dart';
import 'package:dwino_ai/features/session/session_view.dart';
import 'package:dwino_ai/features/system/system_pages.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A Tutor_Session. It opens the session, takes the writer lease and shows which Workspace pays for it
/// (Requirements 18.10, 19) and shows the Tutor session itself. [boardArea] replaces it, for tests.
class SessionPage extends ConsumerWidget {
  final String workspaceId;
  final String sessionId;

  /// Replaces the session content, for tests.
  final Widget? boardArea;

  const SessionPage({super.key, required this.workspaceId, required this.sessionId, this.boardArea});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr;
    // Before the session opens, so no lease is taken on a browser that can't run it.
    ref.watch(browserVerdictProvider);
    final unavailable = tutorUnavailableMessage(ref, t);
    if (unavailable != null && boardArea == null) return TutorUnavailablePage(message: unavailable);
    final open = ref.watch(sessionOpenProvider(workspaceId, sessionId));
    switch (open.load) {
      case SessionLoad.loading:
        return const Padding(padding: EdgeInsets.all(DwinoSpacing.xl), child: SkeletonList(itemCount: 1));
      case SessionLoad.notFound:
        return const NoAccessPage(notFound: true);
      case SessionLoad.failed:
        return ErrorState(
          message: t.session.loadFailed,
          onRetry: () => ref.invalidate(sessionOpenProvider(workspaceId, sessionId)),
        );
      case SessionLoad.ready:
        break;
    }

    final workspaceName = ref.watch(workspaceProvider(workspaceId)).value?.name ?? '';
    final controller = ref.read(sessionOpenProvider(workspaceId, sessionId).notifier);
    final banner = switch (open.lease) {
      LeaseStatus.heldByOther => (t.session.heldByOther, t.session.takeOver, controller.takeOver),
      LeaseStatus.takenOver => (t.session.takenOver, t.session.takeOver, controller.takeOver),
      LeaseStatus.unreachable => (t.session.unreachable, t.session.retry, controller.retry),
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, DwinoSpacing.md, DwinoSpacing.lg, DwinoSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    open.value?.title.isNotEmpty == true ? open.value!.title : t.home.untitled,
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (workspaceName.isNotEmpty)
                Text(t.home.payingWorkspace(name: workspaceName), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        if (open.needsUpdate)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.lg),
            child: StatusBanner(kind: StatusKind.warning, message: t.session.needsUpdate),
          )
        else if (banner != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg),
            child: StatusBanner(kind: StatusKind.info, message: banner.$1, actionLabel: banner.$2, onAction: banner.$3),
          ),
        Expanded(
          child:
              boardArea ??
              (open.value == null
                  ? const SizedBox.shrink()
                  : TutorSessionView(
                      key: ValueKey(sessionId),
                      session: open.value!,
                      holding: open.lease == LeaseStatus.holding,
                      workspaceName: workspaceName,
                    )),
        ),
      ],
    );
  }
}
