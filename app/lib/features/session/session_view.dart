// The Tutor session screen's content: the board with its overlays, the status indicators, the banners and the
// control cluster (Requirements 13, 19, 21, 22, 24, 26, 29, 34, 38, 39). The state of the Tutor, the voice and the
// credits lives in [TutorSessionRuntime]; this widget only renders it.
import 'dart:async';

import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:dwino_ai/features/session/session_controls.dart';
import 'package:dwino_ai/features/session/session_upload_sheet.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_overlays.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/board_resume.dart';
import 'package:dwino_ai/features/tutor/board/board_toolbar.dart';
import 'package:dwino_ai/features/tutor/board/board_view.dart';
import 'package:dwino_ai/features/tutor/board/camera_director.dart';
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart' show TurnRejection;
import 'package:dwino_ai/features/tutor/playback/board_playback_adapter.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_runtime.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_error.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_providers.dart';
import 'package:dwino_ai/features/tutor/voice/turn_status.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

bool get _mobile =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Web and macOS get keyboard shortcuts for the non-drawing controls (Requirement 21.11).
bool get _hasKeyboardShortcuts => kIsWeb || defaultTargetPlatform == TargetPlatform.macOS;

class TutorSessionView extends ConsumerStatefulWidget {
  final TutorSession session;

  /// This device holds the writer lease. Without it the board is read-only and voice is off.
  final bool holding;
  final String workspaceName;
  const TutorSessionView({super.key, required this.session, required this.holding, required this.workspaceName});

  @override
  ConsumerState<TutorSessionView> createState() => _TutorSessionViewState();
}

class _TutorSessionViewState extends ConsumerState<TutorSessionView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final BoardOverlays _overlays = BoardOverlays();
  BoardController? _board;
  BoardPlaybackAdapter? _adapter;
  CameraDirector? _camera;
  TutorSessionRuntime? _runtime;
  bool _failed = false;
  bool _reduced = false;

  String get _workspaceId => widget.session.workspaceId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_mobile) {
      const landscape = [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];
      SystemChrome.setPreferredOrientations(landscape);
    }
    unawaited(_init());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  Future<void> _init() async {
    try {
      final snapshot = await BoardResume.load(
        ref.read(eventRepositoryProvider),
        widget.session.id,
        checkpointSeq: widget.session.checkpointSeq,
      );
      if (!mounted) return;
      final board = BoardController(initial: snapshot.state)..readOnly.value = !widget.holding;
      board.viewport.set(zoom: snapshot.viewport.zoom, center: snapshot.viewport.center);
      final camera = CameraDirector(viewport: board.viewport, vsync: this, reducedMotion: () => _reduced);
      final adapter = BoardPlaybackAdapter(
        board: board,
        camera: camera,
        overlays: _overlays,
        vsync: this,
        reducedMotion: () => _reduced,
      );
      final colors = context.colors;
      final runtime = TutorSessionRuntime.create(
        container: ProviderScope.containerOf(context),
        session: widget.session,
        board: board,
        capture: BoardCapture(
          source: () => board.committedState,
          paper: colors.boardPaper,
          palette: BoardInkPalette.of(colors),
        ),
        playbackBoard: adapter,
      )..confirmCost = (cost) => mounted ? confirmCost(context, cost) : Future.value(false);
      await runtime.start();
      if (!mounted) {
        await runtime.dispose();
        return;
      }
      setState(() {
        _board = board;
        _camera = camera;
        _adapter = adapter;
        _runtime = runtime;
      });
      unawaited(runtime.reconcile(holding: widget.holding));
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(TutorSessionView old) {
    super.didUpdateWidget(old);
    if (old.holding != widget.holding) {
      _board?.readOnly.value = !widget.holding;
      unawaited(_runtime?.reconcile(holding: widget.holding));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) unawaited(_runtime?.onBackground());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_mobile) SystemChrome.setPreferredOrientations(const []);
    final runtime = _runtime;
    final board = _board;
    final adapter = _adapter;
    final camera = _camera;
    // The journal writes what is left before the board goes away.
    unawaited(
      (runtime?.dispose() ?? Future<void>.value()).whenComplete(() {
        adapter?.dispose();
        camera?.dispose();
        board?.dispose();
      }),
    );
    _overlays.dispose();
    super.dispose();
  }

  Future<void> _end() async {
    await _runtime?.flush();
    if (mounted) context.go(AppPaths.home(_workspaceId));
  }

  void _menu(SessionMenuAction action) {
    final board = _board;
    switch (action) {
      case SessionMenuAction.undo:
        board?.undo();
      case SessionMenuAction.redo:
        board?.redo();
      case SessionMenuAction.memory:
        context.push(AppPaths.memory(_workspaceId));
      case SessionMenuAction.end:
        unawaited(_end());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(modelPackReadyProvider, (_, _) => unawaited(_runtime?.reconcile(holding: widget.holding)));
    final runtime = _runtime;
    final board = _board;
    if (_failed) {
      return ErrorState(message: context.tr.session.loadFailed, onRetry: () => setState(() => _failed = false));
    }
    if (runtime == null || board == null) {
      return const Padding(padding: EdgeInsets.all(DwinoSpacing.xl), child: SkeletonList(itemCount: 1));
    }
    final content = Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: BoardView(controller: board, overlays: _overlays),
              ),
              Positioned(
                top: DwinoSpacing.sm,
                left: DwinoSpacing.sm,
                right: DwinoSpacing.sm,
                child: _Banners(runtime: runtime, workspaceId: _workspaceId, workspaceName: widget.workspaceName),
              ),
              Positioned(
                bottom: DwinoSpacing.md,
                left: DwinoSpacing.lg,
                right: DwinoSpacing.lg,
                child: Center(child: _CaptionPill(runtime: runtime)),
              ),
            ],
          ),
        ),
        _BottomBar(
          runtime: runtime,
          board: board,
          holding: widget.holding,
          showMemory: runtime.tutor.personal,
          onMenu: _menu,
        ),
      ],
    );
    if (!_hasKeyboardShortcuts) return content;
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? const SingleActivator(LogicalKeyboardKey.keyZ, meta: true)
        : const SingleActivator(LogicalKeyboardKey.keyZ, control: true);
    final redo = defaultTargetPlatform == TargetPlatform.macOS
        ? const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true)
        : const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyM): () => unawaited(runtime.setMuted(!runtime.muted.value)),
        const SingleActivator(LogicalKeyboardKey.keyC): () => runtime.captionsOn.value = !runtime.captionsOn.value,
        modifier: board.undo,
        redo: board.redo,
      },
      child: Focus(autofocus: true, child: content),
    );
  }
}

/// The bottom row: the board tools and the control cluster.
class _BottomBar extends StatelessWidget {
  final TutorSessionRuntime runtime;
  final BoardController board;
  final bool holding;
  final bool showMemory;
  final ValueChanged<SessionMenuAction> onMenu;
  const _BottomBar({
    required this.runtime,
    required this.board,
    required this.holding,
    required this.showMemory,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.sm),
          child: Row(
            children: [
              Expanded(child: BoardToolbar(controller: board)),
              ListenableBuilder(
                listenable: Listenable.merge([
                  runtime.muted,
                  runtime.captionsOn,
                  runtime.uploads,
                  runtime.tutor.state,
                  board.state,
                ]),
                builder: (context, _) => SessionControlCluster(
                  muted: runtime.muted.value,
                  captionsOn: runtime.captionsOn.value,
                  speaking: runtime.tutor.state.value.phase == TutorPhase.speaking,
                  uploadCount: runtime.uploads.value.length,
                  canUndo: board.canUndo && holding,
                  canRedo: board.canRedo && holding,
                  showMemory: showMemory,
                  onToggleMute: () => unawaited(runtime.setMuted(!runtime.muted.value)),
                  onToggleCaptions: () => runtime.captionsOn.value = !runtime.captionsOn.value,
                  onUpload: () => unawaited(showUploadSheet(context, runtime)),
                  onStop: () => unawaited(runtime.tutor.stop()),
                  onMenu: onMenu,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The caption of the chunk that is playing, over the bottom of the board (Requirement 29.5).
class _CaptionPill extends StatelessWidget {
  final TutorSessionRuntime runtime;
  const _CaptionPill({required this.runtime});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListenableBuilder(
      listenable: Listenable.merge([runtime.caption, runtime.captionsOn]),
      builder: (context, _) {
        final SpeechCaption? caption = runtime.caption.value;
        if (caption == null || !(runtime.captionsOn.value || caption.forced)) return const SizedBox.shrink();
        return Semantics(
          liveRegion: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceRaised.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(DwinoRadius.md),
                border: Border.all(color: colors.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.sm),
                child: Text(caption.text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Status pill and every banner of the screen: offline, credits, the Tutor failing, voice setup and microphone
/// problems. They overlay the board so nothing moves when one appears.
class _Banners extends ConsumerStatefulWidget {
  final TutorSessionRuntime runtime;
  final String workspaceId;
  final String workspaceName;
  const _Banners({required this.runtime, required this.workspaceId, required this.workspaceName});

  @override
  ConsumerState<_Banners> createState() => _BannersState();
}

class _BannersState extends ConsumerState<_Banners> {
  bool _lowDismissed = false;

  TutorSessionRuntime get _r => widget.runtime;

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final online = ref.watch(onlineProvider).value ?? true;
    final balance = ref.watch(creditBalanceProvider(widget.workspaceId)).value;
    final encoder = ref.watch(capabilityControllerProvider.select((s) => s.resolution(Feature.videoEncoder).state));
    final mic = ref.watch(microphoneProvider);
    final packReady = ref.watch(modelPackReadyProvider);
    final unsupported = encoder == FeatureState.unavailable || encoder == FeatureState.demoted;

    return ListenableBuilder(
      listenable: Listenable.merge([_r.tutor.state, _r.rejection, _r.turnState, _r.muted]),
      builder: (context, _) {
        final tutor = _r.tutor.state.value;
        final banners = <Widget>[
          if (!online) OfflineBanner(onRetry: null),
          if (needsFeatureNotice(encoder)) FeatureUnavailableNotice(feature: Feature.videoEncoder, reason: encoder),
          if (!packReady && !unsupported) const ModelSetupPrompt(),
          ..._tutorBanner(context, tutor),
          if (_r.rejection.value != null)
            StatusBanner(
              kind: StatusKind.warning,
              message: switch (_r.rejection.value!) {
                TurnRejection.unsupported => t.capability.fallbackVideoEncoder,
                TurnRejection.tooLarge => t.session.rejectedTooLarge,
                TurnRejection.encoderFailed => t.session.rejectedEncoder,
                TurnRejection.persistFailed => t.session.rejectedPersist,
              },
            ),
          if (balance != null && !_lowDismissed && tutor.error is! InsufficientCredits)
            if (balance.availableMicro <= 0)
              StatusBanner(kind: StatusKind.warning, message: t.credits.exhausted, onDismiss: _dismissLow)
            else if (balance.low)
              StatusBanner(
                kind: StatusKind.warning,
                message: t.credits.low(amount: balanceText(balance.availableMicro)),
                onDismiss: _dismissLow,
              ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(alignment: Alignment.centerRight, child: _status(mic, tutor)),
            for (final b in banners)
              Padding(
                padding: const EdgeInsets.only(top: DwinoSpacing.sm),
                child: b,
              ),
            StreamBuilder<MicState>(
              stream: mic.states,
              initialData: mic.state,
              builder: (context, snap) => switch (snap.data) {
                MicState.permissionDenied => Padding(
                  padding: const EdgeInsets.only(top: DwinoSpacing.sm),
                  child: StatusBanner(
                    kind: StatusKind.info,
                    message: t.turn.permissionDenied,
                    actionLabel: t.turn.permissionAction,
                    onAction: () => unawaited(mic.retryPermission()),
                  ),
                ),
                MicState.failed => Padding(
                  padding: const EdgeInsets.only(top: DwinoSpacing.sm),
                  child: StatusBanner(
                    kind: StatusKind.info,
                    message: switch (mic.failure) {
                      MicrophoneError.noInputDevice => t.turn.micNoInputDevice,
                      MicrophoneError.insecureContext => t.turn.micInsecureContext,
                      _ => t.turn.micOther,
                    },
                    actionLabel: t.turn.micRetry,
                    onAction: () => unawaited(mic.retryPermission()),
                  ),
                ),
                _ => const SizedBox.shrink(),
              },
            ),
          ],
        );
      },
    );
  }

  void _dismissLow() => setState(() => _lowDismissed = true);

  Widget _status(MicrophoneController mic, TutorTurnState tutor) => StreamBuilder<MicState>(
    stream: mic.states,
    initialData: mic.state,
    builder: (context, snap) {
      final indicator = tutor.phase == TutorPhase.thinking
          ? TurnIndicator.thinking
          : turnIndicatorOf(_r.turnState.value, muted: _r.muted.value, mic: snap.data ?? MicState.closed);
      return TurnStatusIndicator(indicator: indicator);
    },
  );

  /// What a failed or unanswered turn shows, with the Retry action (Requirements 13.4, 24.18, 34.5).
  List<Widget> _tutorBanner(BuildContext context, TutorTurnState tutor) {
    final t = context.tr;
    void retry() => unawaited(_r.tutor.retryTurn());
    final error = tutor.error;
    if (tutor.phase == TutorPhase.failed && error != null) {
      return [
        switch (error) {
          InsufficientCredits(:final requiredMicro, :final availableMicro) => InsufficientCreditsMessage(
            workspaceId: widget.workspaceId,
            workspaceName: widget.workspaceName,
            requiredMicro: requiredMicro,
            availableMicro: availableMicro,
            onSend: tutor.canRetry ? retry : null,
          ),
          DailyCapReached(:final resetAt) => DailyCapMessage(resetAt: resetAt),
          _ => StatusBanner(
            kind: StatusKind.danger,
            message: error.message(t),
            actionLabel: tutor.canRetry ? t.session.sendAgain : null,
            onAction: tutor.canRetry ? retry : null,
          ),
        },
      ];
    }
    if (tutor.phase == TutorPhase.idle && tutor.canRetry) {
      return [
        StatusBanner(
          kind: StatusKind.info,
          message: t.session.unanswered,
          actionLabel: t.session.sendAgain,
          onAction: retry,
        ),
      ];
    }
    return const [];
  }
}
