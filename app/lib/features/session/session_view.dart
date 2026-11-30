// The Tutor session screen's content: the board with the tools, the status indicators, the banners and the control
// cluster floating over it (Requirements 13, 19, 21, 22, 24, 26, 29, 34, 38, 39). The state of the Tutor, the voice and the
// credits lives in [TutorSessionRuntime]; this widget only renders it.
import 'dart:async';

import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/widgets/floating_panel.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/credits/credit_widgets.dart';
import 'package:dwino_ai/core/widgets/confirm_cost.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:dwino_ai/features/models/model_setup_flow.dart';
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
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_runtime.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_error.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_providers.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart' show TutorActivity;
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
import 'package:material_symbols_icons/symbols.dart';

bool get _mobile =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Web and macOS get keyboard shortcuts for the non-drawing controls (Requirement 21.11).
bool get _hasKeyboardShortcuts => kIsWeb || defaultTargetPlatform == TargetPlatform.macOS;

class TutorSessionView extends ConsumerStatefulWidget {
  final TutorSession session;

  /// This device holds the writer lease. Without it the board is read-only and voice is off.
  final bool holding;
  final String workspaceName;

  /// Whether the screen is in full screen (title bar hidden). The view shows a toggle when this is given.
  final ValueNotifier<bool>? fullscreen;

  /// Set to a listenable that notifies when a turn is sent or a reply arrives, while the session runs, so the
  /// history can follow along.
  final ValueNotifier<Listenable?>? activity;

  /// Set to the voice variant of the running session, so the top bar can show it below the title.
  final ValueNotifier<ValueListenable<ModelVariant?>?>? voiceVariant;
  const TutorSessionView({
    super.key,
    required this.session,
    required this.holding,
    required this.workspaceName,
    this.fullscreen,
    this.activity,
    this.voiceVariant,
  });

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
      final runtime =
          TutorSessionRuntime.create(
              container: ProviderScope.containerOf(context),
              session: widget.session,
              board: board,
              capture: BoardCapture(
                source: () => board.committedState,
                paper: colors.boardPaper,
                palette: BoardInkPalette.of(colors),
              ),
              playbackBoard: adapter,
            )
            ..confirmCost = ((cost) => mounted ? confirmCost(context, cost) : Future.value(false))
            ..onSpeechUnavailable = () {
              if (mounted) Toast.show(context, context.tr.capability.speechUnavailable, kind: StatusKind.warning);
            };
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
      widget.activity?.value = runtime.tutor.state;
      widget.voiceVariant?.value = runtime.voiceVariant;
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
    if (widget.activity?.value == _runtime?.tutor.state) widget.activity?.value = null;
    if (widget.voiceVariant?.value == _runtime?.voiceVariant) widget.voiceVariant?.value = null;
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

  @override
  Widget build(BuildContext context) {
    ref.listen(modelPackReadyProvider, (_, _) => unawaited(_runtime?.reconcile(holding: widget.holding)));
    // A VAD retry that passes starts voice without leaving the screen.
    ref.listen(
      capabilityControllerProvider.select((s) => s.resolution(Feature.vad).state),
      (_, _) => unawaited(_runtime?.reconcile(holding: widget.holding)),
    );
    final runtime = _runtime;
    final board = _board;
    if (_failed) {
      return ErrorState(message: context.tr.session.loadFailed, onRetry: () => setState(() => _failed = false));
    }
    if (runtime == null || board == null) {
      return const Padding(padding: EdgeInsets.all(DwinoSpacing.xl), child: SkeletonList(itemCount: 1));
    }
    final content = LayoutBuilder(
      builder: (context, box) {
        // Small phones and phones in landscape have little height: the tools fold behind a "more" button.
        final compact = box.maxWidth < DwinoLayout.compactMax || box.maxHeight < _compactHeight;
        return Stack(
          children: [
            Positioned.fill(
              child: BoardView(controller: board, overlays: _overlays),
            ),
            _Floating(
              compact: compact,
              alignment: compact ? AlignmentDirectional.centerStart : AlignmentDirectional.topStart,
              child: RepaintBoundary(
                child: BoardToolbar(controller: board, compact: compact),
              ),
            ),
            _Floating(
              compact: compact,
              alignment: compact ? AlignmentDirectional.centerEnd : AlignmentDirectional.topEnd,
              child: _Controls(compact: compact, runtime: runtime, fullscreen: widget.fullscreen),
            ),
            Positioned(
              bottom: DwinoSpacing.md,
              left: DwinoSpacing.lg,
              right: DwinoSpacing.lg,
              child: Center(child: _CaptionPill(runtime: runtime)),
            ),
            Positioned(
              right: DwinoSpacing.sm,
              bottom: DwinoSpacing.sm,
              child: _StopButton(runtime: runtime),
            ),
            Positioned(
              top: DwinoSpacing.sm,
              left: DwinoSpacing.sm,
              right: DwinoSpacing.sm,
              child: _Banners(runtime: runtime, workspaceId: _workspaceId, workspaceName: widget.workspaceName),
            ),
          ],
        );
      },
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

/// Shorter than this, the board tools fold behind a "more" button.
const double _compactHeight = 560;

/// Places an overlay at one side of the board. When the overlay is taller than the board it scrolls instead of
/// overflowing. Only the overlay takes pointer events; the rest of the area stays the board's.
class _Floating extends StatelessWidget {
  final AlignmentGeometry alignment;
  final bool compact;
  final Widget child;
  const _Floating({required this.alignment, required this.compact, required this.child});

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: DwinoBoardChrome.compactInset, vertical: DwinoSpacing.xs)
          : const EdgeInsets.fromLTRB(
              DwinoBoardChrome.edgeInset,
              DwinoBoardChrome.topInset,
              DwinoBoardChrome.edgeInset,
              DwinoBoardChrome.edgeInset,
            ),
      child: LayoutBuilder(
        builder: (context, box) => Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

/// The control cluster in a floating panel. On a compact layout it folds behind one button.
class _Controls extends StatefulWidget {
  final bool compact;
  final TutorSessionRuntime runtime;
  final ValueNotifier<bool>? fullscreen;
  const _Controls({required this.compact, required this.runtime, required this.fullscreen});

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final runtime = widget.runtime;
    final full = widget.fullscreen;
    final cluster = ListenableBuilder(
      listenable: Listenable.merge([runtime.muted, runtime.captionsOn, runtime.uploads, ?full]),
      builder: (context, _) => SessionControlCluster(
        axis: Axis.vertical,
        muted: runtime.muted.value,
        captionsOn: runtime.captionsOn.value,
        uploadCount: runtime.uploads.value.length,
        fullscreen: full?.value ?? false,
        onToggleFullscreen: full == null ? null : () => full.value = !full.value,
        onToggleMute: () => unawaited(runtime.setMuted(!runtime.muted.value)),
        onToggleCaptions: () => runtime.captionsOn.value = !runtime.captionsOn.value,
        onUpload: () => unawaited(showUploadSheet(context, runtime)),
      ),
    );
    if (!widget.compact) {
      return FloatingPanel(
        radius: DwinoBoardChrome.clusterRadius,
        padding: const EdgeInsets.symmetric(vertical: DwinoBoardChrome.gap),
        child: cluster,
      );
    }
    return FloatingPanel(
      radius: DwinoBoardChrome.clusterRadius,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelButton(
            icon: Symbols.more_horiz,
            tooltip: context.tr.session.controls,
            selected: _open,
            dense: false,
            onPressed: () => setState(() => _open = !_open),
          ),
          if (_open) cluster,
        ],
      ),
    );
  }
}

/// Stops the Tutor while it speaks or draws.
class _StopButton extends StatelessWidget {
  final TutorSessionRuntime runtime;
  const _StopButton({required this.runtime});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<TutorTurnState>(
      valueListenable: runtime.tutor.state,
      builder: (context, state, _) {
        if (state.phase != TutorPhase.speaking) return const SizedBox.shrink();
        return FilledButton.icon(
          onPressed: () => unawaited(runtime.tutor.stop()),
          style: FilledButton.styleFrom(
            backgroundColor: c.danger,
            foregroundColor: c.surface,
            visualDensity: VisualDensity.compact,
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.md - 2, vertical: DwinoBoardChrome.gap),
          ),
          icon: const Icon(Symbols.stop),
          label: Text(context.tr.session.stop),
        );
      },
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
              decoration: context.isSpooky
                  ? ShapeDecoration(
                      color: colors.surfaceRaised.withValues(alpha: 0.92),
                      shape: JaggedBorder(side: BorderSide(color: colors.brand.withValues(alpha: 0.6)), chamfer: 8),
                    )
                  : BoxDecoration(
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

/// Banners stay narrow enough to leave the tool bars at the sides of the board free.
const double _bannerMaxWidth = 560;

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
    final vad = ref.watch(capabilityControllerProvider.select((s) => s.resolution(Feature.vad).state));
    final checkNeeded = ref.watch(voiceCheckNeededProvider);
    // A voice check running (the setup sheet's check, a Retry, or reading the stored result).
    final voiceChecking = ref.watch(
      capabilityControllerProvider.select(
        (s) => s.checking.contains(Feature.vad) || s.checking.contains(Feature.turnDetector),
      ),
    );

    return ListenableBuilder(
      listenable: Listenable.merge([
        _r.tutor.state,
        _r.rejection,
        _r.turnState,
        _r.muted,
        _r.voiceStartFailed,
        _r.voicePreparing,
      ]),
      builder: (context, _) {
        final tutor = _r.tutor.state.value;
        final banners = <Widget>[
          if (!online) OfflineBanner(onRetry: null),
          if (needsFeatureNotice(encoder)) FeatureUnavailableNotice(feature: Feature.videoEncoder, reason: encoder),
          // Missing files, or stored files without a passed check: one banner that opens the setup.
          if (!unsupported && (!packReady || checkNeeded)) const ModelSetupPrompt(),
          // Without the VAD the tutor cannot hear the Student; say so instead of a silent "voice off".
          if (packReady && needsFeatureNotice(vad)) FeatureUnavailableNotice(feature: Feature.vad, reason: vad),
          if (_r.voiceStartFailed.value && !needsFeatureNotice(vad))
            StatusBanner(
              kind: StatusKind.warning,
              message: t.turn.voiceStartFailed,
              actionLabel: t.turn.micRetry,
              onAction: () => unawaited(_r.retryVoice()),
            ),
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
        Widget banner(Widget child) => Padding(
          padding: const EdgeInsets.only(top: DwinoSpacing.sm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _bannerMaxWidth),
            child: child,
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _status(mic, tutor, preparing: packReady && (voiceChecking || _r.voicePreparing.value)),
            for (final b in banners) banner(b),
            StreamBuilder<MicState>(
              stream: mic.states,
              initialData: mic.state,
              builder: (context, snap) => switch (snap.data) {
                MicState.permissionDenied => banner(
                  StatusBanner(
                    kind: StatusKind.info,
                    message: t.turn.permissionDenied,
                    actionLabel: t.turn.permissionAction,
                    onAction: () => unawaited(mic.retryPermission()),
                  ),
                ),
                MicState.failed => banner(
                  StatusBanner(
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

  Widget _status(MicrophoneController mic, TutorTurnState tutor, {required bool preparing}) => StreamBuilder<MicState>(
    stream: mic.states,
    initialData: mic.state,
    builder: (context, snap) {
      final indicator = tutor.phase == TutorPhase.optimizing
          ? TurnIndicator.optimizing
          : tutor.phase == TutorPhase.thinking
          ? TurnIndicator.thinking
          : turnIndicatorOf(
              _r.turnState.value,
              muted: _r.muted.value,
              mic: snap.data ?? MicState.closed,
              preparing: preparing,
            );
      return ValueListenableBuilder<TutorActivity?>(
        valueListenable: _r.engine.activity,
        builder: (context, activity, _) => TurnStatusIndicator(
          indicator: indicator,
          thought: indicator == TurnIndicator.thinking && tutor.phase == TutorPhase.thinking ? tutor.thought : null,
          // The Student's own turn (heard, being sent) wins over the Tutor's playback.
          activity: indicator == TurnIndicator.capturing || indicator == TurnIndicator.sending ? null : activity,
        ),
      );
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
