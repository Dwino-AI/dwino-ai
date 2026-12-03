import 'dart:async';

import 'package:dwino_ai/core/utils/browser_fullscreen.dart';
import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/core/capability/tutor_unavailable.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/widgets/spider_host.dart' show SpiderFree;
import 'package:dwino_ai/core/widgets/model_variant_label.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/session/history/session_history_sheet.dart';
import 'package:dwino_ai/features/session/local_voice_prompt.dart';
import 'package:dwino_ai/features/session/session_open_controller.dart';
import 'package:dwino_ai/features/session/session_view.dart';
import 'package:dwino_ai/features/system/system_pages.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

/// A Tutor_Session. It opens the session, takes the writer lease and shows the model variants in use below the
/// title (Requirements 18.10, 19, 31.13). The Workspace that pays is shown by the switcher. It shows the Tutor session itself. [boardArea] replaces it, for tests.
///
/// The screen is the board with floating tools under a slim top bar. The session can also go full screen, which
/// hides the top bar.
class SessionPage extends ConsumerStatefulWidget {
  final String workspaceId;
  final String sessionId;

  /// Replaces the session content, for tests.
  final Widget? boardArea;

  const SessionPage({super.key, required this.workspaceId, required this.sessionId, this.boardArea});

  @override
  ConsumerState<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends ConsumerState<SessionPage> {
  final ValueNotifier<bool> _fullscreen = ValueNotifier(false);
  final ValueNotifier<Listenable?> _activity = ValueNotifier(null);
  final ValueNotifier<ValueListenable<ModelVariant?>?> _voiceVariant = ValueNotifier(null);

  bool get _mobile =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  late final SessionProcessing _processing;

  /// The session's `lastSeq` when it was first shown. Null until the session has loaded, so a screen that never
  /// opened the session reports nothing.
  int? _openedLastSeq;

  /// The recommendation of the on-device voice is offered once per visit.
  bool _voiceOffered = false;

  @override
  void initState() {
    super.initState();
    _processing = ref.read(sessionProcessingProvider.notifier);
    _fullscreen.addListener(_onFullscreen);
    // Leaving the browser's full screen by Esc or the browser's controls also shows the title bar again.
    _stopFullscreenExit = onBrowserFullscreenExit(() => _fullscreen.value = false);
  }

  void Function()? _stopFullscreenExit;

  /// On phones and tablets full screen also hides the system bars until the user swipes them in. On the web it also
  /// puts the browser window in full screen (the toggle is a tap, which the Fullscreen API needs to enter).
  void _onFullscreen() {
    if (kIsWeb) setBrowserFullscreen(_fullscreen.value);
    if (!_mobile) return;
    SystemChrome.setEnabledSystemUIMode(_fullscreen.value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    // The screen closes (an app pause does not dispose it): the service decides whether the session is processed.
    final opened = _openedLastSeq;
    if (opened != null) {
      unawaited(
        _processing.sessionClosed(workspaceId: widget.workspaceId, sessionId: widget.sessionId, openedLastSeq: opened),
      );
    }
    _fullscreen.removeListener(_onFullscreen);
    _stopFullscreenExit?.call();
    if (_mobile && _fullscreen.value) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (kIsWeb && _fullscreen.value) setBrowserFullscreen(false);
    _fullscreen.dispose();
    _activity.dispose();
    _voiceVariant.dispose();
    super.dispose();
  }

  void _offerLocalVoice() {
    if (_voiceOffered) return;
    _voiceOffered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(offerLocalVoice(context, ref));
    });
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppPaths.home(widget.workspaceId));
    }
  }

  @override
  Widget build(BuildContext context) => SpiderFree(child: _buildPage(context));

  Widget _buildPage(BuildContext context) {
    final t = context.tr;
    // Before the session opens, so no lease is taken on a browser that can't run it.
    ref.watch(browserVerdictProvider);
    final unavailable = tutorUnavailableMessage(ref, t);
    if (unavailable != null && widget.boardArea == null) return TutorUnavailablePage(message: unavailable);
    final open = ref.watch(sessionOpenProvider(widget.workspaceId, widget.sessionId));
    _openedLastSeq ??= open.value?.lastSeq;
    final workspaceName = ref.watch(workspaceProvider(widget.workspaceId)).value?.name ?? '';
    final title = open.value?.title.isNotEmpty == true ? open.value!.title : t.home.untitled;

    final Widget body;
    switch (open.load) {
      case SessionLoad.loading:
        body = const Padding(padding: EdgeInsets.all(DwinoSpacing.xl), child: SkeletonList(itemCount: 1));
      case SessionLoad.notFound:
        body = const NoAccessPage(notFound: true);
      case SessionLoad.failed:
        body = ErrorState(
          message: t.session.loadFailed,
          onRetry: () => ref.invalidate(sessionOpenProvider(widget.workspaceId, widget.sessionId)),
        );
      case SessionLoad.ready:
        body = _ready(context, open, workspaceName);
        if (open.lease == LeaseStatus.holding && widget.boardArea == null) _offerLocalVoice();
    }

    // The bar grows with the text size, so a large font never overflows it.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return ValueListenableBuilder<bool>(
      valueListenable: _fullscreen,
      builder: (context, fullscreen, _) => Scaffold(
        appBar: fullscreen
            ? null
            : AppBar(
                toolbarHeight: (DwinoLayout.minTarget + DwinoSpacing.xl) * scale,
                automaticallyImplyLeading: false,
                leading: IconAction(icon: Symbols.arrow_back, tooltip: t.session.leave, onPressed: _leave),
                centerTitle: true,
                actions: [
                  if (open.load == SessionLoad.ready && open.value != null)
                    IconAction(
                      icon: Symbols.history,
                      tooltip: t.history.open,
                      onPressed: () =>
                          showSessionHistory(context, sessionId: widget.sessionId, changes: _activity.value),
                    ),
                  const SizedBox(width: DwinoSpacing.xs),
                ],
                shape: context.isSpooky
                    ? JaggedBorder(
                        side: BorderSide(color: context.colors.brand.withValues(alpha: 0.6)),
                        chamfer: 0,
                        toothDepth: 5,
                        toothWidth: 24,
                      )
                    : Border(bottom: BorderSide(color: context.colors.hairline)),
                title: Semantics(
                  header: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (open.load == SessionLoad.ready && open.value != null)
                        _VariantLabels(voiceVariant: _voiceVariant),
                    ],
                  ),
                ),
              ),
        body: SafeArea(top: fullscreen, child: body),
      ),
    );
  }

  Widget _ready(BuildContext context, SessionOpenState open, String workspaceName) {
    final t = context.tr;
    final controller = ref.read(sessionOpenProvider(widget.workspaceId, widget.sessionId).notifier);
    final banner = switch (open.lease) {
      LeaseStatus.heldByOther => (t.session.heldByOther, t.session.takeOver, controller.takeOver),
      LeaseStatus.takenOver => (t.session.takenOver, t.session.takeOver, controller.takeOver),
      LeaseStatus.unreachable => (t.session.unreachable, t.session.retry, controller.retry),
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open.needsUpdate)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.lg),
            child: StatusBanner(kind: StatusKind.warning, message: t.session.needsUpdate),
          )
        else if (banner != null)
          Padding(
            padding: const EdgeInsets.all(DwinoSpacing.sm),
            child: StatusBanner(kind: StatusKind.info, message: banner.$1, actionLabel: banner.$2, onAction: banner.$3),
          ),
        Expanded(
          child:
              widget.boardArea ??
              (open.value == null
                  ? const SizedBox.shrink()
                  : TutorSessionView(
                      key: ValueKey(widget.sessionId),
                      session: open.value!,
                      holding: open.lease == LeaseStatus.holding,
                      workspaceName: workspaceName,
                      fullscreen: _fullscreen,
                      activity: _activity,
                      voiceVariant: _voiceVariant,
                    )),
        ),
      ],
    );
  }
}

/// The Tutor model (always cloud) and the voice, below the session title. The voice follows the speech engine in
/// use and is hidden while replies show as captions only.
class _VariantLabels extends StatelessWidget {
  final ValueNotifier<ValueListenable<ModelVariant?>?> voiceVariant;
  const _VariantLabels({required this.voiceVariant});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.modelVariant;
    return Padding(
      padding: const EdgeInsets.only(top: DwinoSpacing.xs),
      child: ValueListenableBuilder<ValueListenable<ModelVariant?>?>(
        valueListenable: voiceVariant,
        builder: (context, source, _) => ValueListenableBuilder<ModelVariant?>(
          valueListenable: source ?? _noVariant,
          builder: (context, voice, _) => Wrap(
            alignment: WrapAlignment.center,
            spacing: DwinoSpacing.xs,
            runSpacing: DwinoSpacing.xs,
            children: [
              ModelVariantLabel(variant: ModelVariant.cloud, subject: t.tutor),
              if (voice != null) ModelVariantLabel(variant: voice, subject: t.voice),
            ],
          ),
        ),
      ),
    );
  }
}

final ValueNotifier<ModelVariant?> _noVariant = ValueNotifier(null);
