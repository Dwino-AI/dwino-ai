// ignore_for_file: prefer_initializing_formals
// Everything one open Tutor_Session needs while its screen is up: the board journal, the voice and capture stack,
// the Tutor controller, speech and playback (design "Architecture", Requirements 18 to 29). The screen builds one
// per open session and disposes it on leaving. Voice runs only while this device holds the writer lease and the
// Model_Pack is ready.
import 'dart:async';
import 'dart:ui' show PlatformDispatcher, Brightness;

import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/features/tutor/session/observation_search.dart';
import 'package:dwino_ai/core/ai/ai_providers.dart';
import 'package:dwino_ai/core/ai/model_variant.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/device_id.dart';
import 'package:dwino_ai/core/data/models/enums.dart' show UiStyle;
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_error.dart' show Cancelled;
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/features/tutor/ai/content_policy.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/fallback_recorder.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_journal.dart';
import 'package:dwino_ai/features/tutor/board/checkpoint_codec.dart'
    show StoredViewport;
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/capture_providers.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool_factory.dart'
    as spool;
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';
import 'package:dwino_ai/features/tutor/session/tutor_turn_calls.dart';
import 'package:dwino_ai/features/tutor/speech/cloud_speech.dart';
import 'package:dwino_ai/features/tutor/speech/local_speech.dart';
import 'package:dwino_ai/features/tutor/speech/speech_engine_selection.dart';
import 'package:dwino_ai/features/tutor/speech/speech_pipeline.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:dwino_ai/features/tutor/speech/audioplayers_chunk_player.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/core/upload/ui_image_resizer.dart';
import 'package:dwino_ai/core/upload/upload_processor.dart';
import 'package:dwino_ai/core/upload/upload_types.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_providers.dart';
import 'package:dwino_ai/features/tutor/voice/silero_speech_gate.dart';
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';
import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';
import 'package:dwino_ai/features/tutor/voice/voice_models.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;

/// Forwards to the voice controller of the moment, so the Tutor controller keeps one driver while the voice stack
/// starts and stops with the writer lease.
class _SwitchableVoice implements TurnVoiceDriver {
  VoiceTurnController? current;

  @override
  Stream<TurnSignal> get signals => const Stream.empty();

  @override
  void boardChanged() => current?.boardChanged();

  @override
  void sendStarted() => current?.sendStarted();

  @override
  void turnDone() => current?.turnDone();
}

/// Picks Local_TTS, Cloud_TTS or captions for each chunk (Property 36).
class _SwitchingSynthesizer implements SpeechSynthesizer, TextSplitPolicy {
  final SpeechEngine Function() _engine;
  final SpeechSynthesizer _local;
  final SpeechSynthesizer _cloud;
  final String Function() _inputs;
  final void Function() _onFailure;
  final void Function(SpeechEngine engine) _onEngine;
  _SwitchingSynthesizer(
    this._engine,
    this._local,
    this._cloud,
    this._inputs,
    this._onFailure,
    this._onEngine,
  );

  /// Cloud speech gets the whole text of a step as one request, because every sentence was a request and the
  /// shared API rate limit was hit during the beta.
  // TODO(rate-limit): split cloud speech into sentences again once the rate limit problem is solved.
  @override
  bool get splitsText => _engine() != SpeechEngine.cloud;

  @override
  Future<SynthesizedChunk> synthesize(String chunk) async {
    final engine = _engine();
    _onEngine(engine);
    try {
      return await switch (engine) {
        SpeechEngine.local => _local.synthesize(chunk),
        SpeechEngine.cloud => _cloud.synthesize(chunk),
        SpeechEngine.captionsOnly => Future<SynthesizedChunk>.error(
          StateError('no speech engine is usable, showing captions only'),
        ),
      };
    } on Object catch (e, st) {
      // A synthesis that Stop or an interruption cancelled is no failure.
      if (e is CloudSpeechUnavailable && e.error is Cancelled) rethrow;
      // The pipeline falls back to a caption; without this line the failure is invisible.
      AppLog.warning(
        LogCode.speechSynthesisFailed,
        error: e,
        stackTrace: st,
        detail:
            'Speech synthesis failed with engine=${engine.name} (${_inputs()}); showing a caption instead',
      );
      _onFailure();
      rethrow;
    }
  }

  @override
  void cancel() {
    _local.cancel();
    _cloud.cancel();
  }
}

class TutorSessionRuntime {
  final String workspaceId;
  final String sessionId;
  final BoardController board;
  final BoardCapture capture;
  final ProviderContainer _c;
  final PlaybackBoard _playbackBoard;
  final _SwitchableVoice _voice = _SwitchableVoice();
  final StreamController<TurnOutcome> _outcomes = StreamController.broadcast();
  final StreamController<TurnSignal> _signals = StreamController.broadcast();
  final StreamController<void> _studentInk = StreamController.broadcast(
    sync: true,
  );
  final List<StreamSubscription<Object?>> _subs = [];
  final PhononSpeech _localSpeech;
  late final SessionEventWriter writer;
  late final BoardJournal journal;
  late final TutorSessionController tutor;
  late final SpeechPipeline speech;
  late final PlaybackEngine engine;
  late final FallbackRecorder _fallbacks;
  late final UploadProcessor _uploads;
  final String _uid;
  final String _locale;

  /// Spooky always counts as dark; otherwise the theme preference, with the system brightness for "system".
  bool _isDarkTheme() {
    if (_c.read(uiStyleChoiceProvider) == UiStyle.spooky) return true;
    return switch (_c.read(themeChoiceProvider)) {
      ThemePreference.dark => true,
      ThemePreference.light => false,
      ThemePreference.system => PlatformDispatcher.instance.platformBrightness == Brightness.dark,
    };
  }
  final DateTime _startedAt;

  /// What the caption pill shows; the screen hides it when captions are off, except a forced one.
  final ValueNotifier<SpeechCaption?> caption = ValueNotifier(null);
  final ValueNotifier<bool> captionsOn = ValueNotifier(true);
  final ValueNotifier<bool> muted = ValueNotifier(false);

  /// The voice stack failed to start (a model would not load, the recorder threw). The screen shows it with a
  /// retry; it clears when voice starts.
  final ValueNotifier<bool> voiceStartFailed = ValueNotifier(false);

  /// The voice stack is being set up (checks, models, recorder). The screen shows it instead of "Voice off".
  final ValueNotifier<bool> voicePreparing = ValueNotifier(false);

  /// How the voice is produced now (cloud or on device), following the active speech engine and changing on a
  /// runtime fallback. Null when replies show as captions only. Display only.
  final ValueNotifier<ModelVariant?> voiceVariant = ValueNotifier(null);
  final ValueNotifier<TurnState> turnState = ValueNotifier(TurnState.idle);

  /// Why the last turn was not sent (encoder missing, too large), until the Student speaks again.
  final ValueNotifier<TurnRejection?> rejection = ValueNotifier(null);

  /// The files chosen for the next turn, ready to send.
  final ValueNotifier<List<ChosenUpload>> uploads = ValueNotifier(const []);

  /// Asked before a cloud call that costs more than the confirmation threshold (Requirement 13.3).
  Future<bool> Function(int maxCostMicro)? confirmCost;

  /// Called once per session, the first time a reply cannot be spoken and shows as captions only.
  void Function()? onSpeechUnavailable;
  bool _speechNoticeShown = false;

  VoiceTurnController? _voiceController;
  TurnPipeline? _pipeline;
  bool _voiceStarting = false;
  bool _holding = false;
  bool _disposed = false;
  List<DatedObservation> _past = const [];
  Future<void>? _voiceStop;

  TutorSessionRuntime._(
    this._c,
    this.workspaceId,
    this.sessionId,
    this.board,
    this.capture,
    this._playbackBoard,
    this._localSpeech,
    this._uid,
    this._locale,
    this._startedAt,
  );

  /// Builds the stack for [session]. [playbackBoard] is the adapter over the screen's board and camera.
  static TutorSessionRuntime create({
    required ProviderContainer container,
    required TutorSession session,
    required BoardController board,
    required BoardCapture capture,
    required PlaybackBoard playbackBoard,
  }) {
    final c = container;
    final uid = c.read(currentUidProvider)!;
    final locale = LocaleSettings.currentLocale.languageTag;
    final startedAt = session.createdAt ?? DateTime.now();
    final local = PhononSpeech(
      open: c.read(localTtsOpenerProvider),
      voiceId: localTtsVoiceFor(locale) ?? kLocalTtsVoices['en']!,
      locale: locale,
    );
    final r = TutorSessionRuntime._(
      c,
      session.workspaceId,
      session.id,
      board,
      capture,
      playbackBoard,
      local,
      uid,
      locale,
      startedAt,
    );
    r._build(session);
    return r;
  }

  bool _featureOk(Feature f) {
    final s = _c.read(capabilityControllerProvider).resolution(f).state;
    return s != FeatureState.unavailable && s != FeatureState.demoted;
  }

  void _build(TutorSession session) {
    final repo = _c.read(sessionRepositoryProvider);
    final events = _c.read(eventRepositoryProvider);
    writer = SessionEventWriter(
      events: events,
      sessionId: sessionId,
      ownerId: _uid,
      deviceId: _c.read(deviceIdProvider),
      sinceStart: () => DateTime.now().difference(_startedAt),
      lastSeq: session.lastSeq,
    );
    journal =
        BoardJournal(
            writer: writer,
            applied: board.applied,
            committed: () => board.committedState,
            viewport: () =>
                StoredViewport(board.viewport.zoom, board.viewport.center),
          )
          ..onWriteError = (error) =>
              AppLog.warning(LogCode.tutorWriteRejected, error: error);
    _uploads = UploadProcessor(
      resizer: const UiImageResizer(),
      maxFileBytes: _c.read(limitsConfigProvider).uploadMaxBytes,
    );

    final cloud = CloudSpeech(
      bundle: () => tutor.currentCalls!.bundle!,
      workspaceId: workspaceId,
      actorId: _uid,
      sessionId: sessionId,
      languageCode: _locale,
    );
    speech = SpeechPipeline(
      synthesizer: _SwitchingSynthesizer(
        _engineNow,
        _localSpeech,
        cloud,
        _engineInputsDescription,
        _noteSpeechUnavailable,
        _noteEngine,
      ),
      player: AudioplayersChunkPlayer(),
      onCaption: (c) => caption.value = c,
    );
    engine = PlaybackEngine(
      board: _playbackBoard,
      speech: speech,
      policy: tutorContentPolicy(),
      onSpoken: (chunk, index) => tutor.noteSpoken(chunk, index),
    );

    final gateway = _c.read(aiGatewayProvider);
    tutor = TutorSessionController(
      sessionId: sessionId,
      workspaceId: workspaceId,
      ownerId: _uid,
      personal: workspaceId == 'p-$_uid',
      locale: () => _locale,
      isDarkTheme: _isDarkTheme,
      openCalls: () => BundleTutorCalls(
        TutorClient(
          workspaceId: workspaceId,
          actorId: _uid,
          sessionId: sessionId,
        ),
        gateway.openBundle(
          workspaceId: workspaceId,
          actorId: _uid,
          sessionId: sessionId,
        ),
        confirm: (cost) => confirmCost?.call(cost) ?? Future.value(true),
      ),
      events: events,
      writer: writer,
      sessions: repo,
      memory: _c.read(memoryRepositoryProvider),
      engine: engine,
      outcomes: _outcomes.stream,
      signals: _signals.stream,
      studentInk: _studentInk.stream,
      voice: _voice,
      startedAt: _startedAt,
      observation: session.observation,
      videoWindow: () =>
          _c.read(thresholdsConfigProvider).transcriptionThreshold,
      pastObservations: () => _past,
      takeAttachments: _takeAttachments,
      // The microphone pauses while the older turns are transcribed; the Student's own mute stays.
      onOptimizing: (optimizing) =>
          _voiceController?.setMuted(optimizing || muted.value),
      boundsOf: (id) => board.committedState.elements
          .where((e) => e.id == id)
          .firstOrNull
          ?.bounds,
      search: SessionObservationSearch(
        service: () => _c.read(retrievalServiceProvider.future),
        listPage: (after) => repo.list(workspaceId, _uid, after: after),
        workspaceId: workspaceId,
        excludeSessionId: sessionId,
      ),
    );

    // The Student's pen strokes are forwarded so the controller can track ink
    // during a voice-halted turn (prevents auto-resume after a false trigger
    // that was followed by drawing). Only the Student's own ops count
    // (Requirement 24.10).
    _subs.add(board.studentInk.listen((_) => _studentInk.add(null)));

    final cloudClient = _c.read(cloudClientProvider);
    _fallbacks = FallbackRecorder(
      sessionId: sessionId,
      writer: writer,
      sessions: repo,
      fallbacks: cloudClient.fallbacks,
      modelIdOf: (f) => cloudClient.resolve(f.role)?.entry.modelId ?? '',
    );
  }

  SpeechEngineInputs _engineInputs() {
    final balance = _c
        .read(creditBalanceProvider(workspaceId))
        .value
        ?.availableMicro;
    return SpeechEngineInputs(
      localAvailable: _c
          .read(capabilityControllerProvider)
          .resolution(Feature.localTts)
          .usable,
      localCoversLocale: localTtsCovers(_locale),
      localEnabled:
          _c.read(flagEnabledProvider(Flag.localTts)) &&
          _c.read(devicePreferencesControllerProvider).localVoice,
      cloudAvailable: _c.read(flagEnabledProvider(Flag.cloudTts)),
      cloudAffordable: balance == null || balance > 0,
    );
  }

  String _engineInputsDescription() {
    final i = _engineInputs();
    return 'localAvailable=${i.localAvailable}, localCoversLocale=${i.localCoversLocale}, '
        'localEnabled=${i.localEnabled}, cloudAvailable=${i.cloudAvailable}, '
        'cloudAffordable=${i.cloudAffordable}, locale=$_locale';
  }

  void _noteSpeechUnavailable() {
    // The reply shows as a caption, so no voice is in use until the next chunk picks an engine.
    if (!_disposed) voiceVariant.value = null;
    if (_speechNoticeShown || _disposed) return;
    _speechNoticeShown = true;
    onSpeechUnavailable?.call();
  }

  SpeechEngine _engineNow() => selectSpeechEngine(_engineInputs());

  void _noteEngine(SpeechEngine engine) {
    if (!_disposed) voiceVariant.value = voiceVariantOf(engine);
  }

  /// Loads the stored conversation and the Observations of earlier sessions, then starts the Tutor loop.
  Future<void> start() async {
    // No check runs here: the home screen's setup (and the start-up run) did them all before the session opened. The
    // session only reads their results; Local_TTS uses its stored pass, else the cloud voice.
    _noteEngine(_engineNow());
    await tutor.start();
    unawaited(_loadPast());
  }

  Future<void> _loadPast() async {
    try {
      final page = await _c
          .read(sessionRepositoryProvider)
          .list(workspaceId, _uid, limit: 4);
      final out = <DatedObservation>[];
      for (final v in page.items) {
        final s = v.valueOrNull;
        if (s == null || s.id == sessionId || s.observation.trim().isEmpty)
          continue;
        final at = s.updatedAt ?? s.createdAt;
        if (at != null) out.add(DatedObservation(at, s.observation));
        if (out.length == 3) break;
      }
      _past = out;
    } on Object {
      // Without them the Tutor still works; the Observations of earlier sessions are context only.
    }
  }

  // ---- voice ----

  /// Applies what the screen knows: whether this device may write, and whether the Model_Pack is ready.
  Future<void> reconcile({required bool holding}) async {
    if (_disposed) return;
    final was = _holding;
    _holding = holding;
    _noteEngine(_engineNow());
    board.readOnly.value = !holding;
    if (holding && !was) writer.resync();
    if (holding) {
      // A VAD demoted while voice runs (its windows keep failing): stop it, so a Retry that passes starts it again
      // with a fresh model state.
      if (_voiceController != null &&
          !_c
              .read(capabilityControllerProvider)
              .resolution(Feature.vad)
              .usable) {
        await _stopVoice();
      }
      await _startVoice();
    } else {
      await _stopVoice();
    }
  }

  /// Starts the voice stack when its parts are ready. Safe to call again, for example when the pack finishes.
  Future<void> _startVoice() async {
    if (_voiceController != null || _voiceStarting || _disposed || !_holding)
      return;
    if (!_c.read(modelPackReadyProvider)) return;
    _voiceStarting = true;
    voicePreparing.value = true;
    try {
      await _voiceStop; // a stop in progress ends first
      // No check runs here. Voice starts when the VAD passed its check in the setup before the session opened; without
      // it voice stays off and the screen offers the setup, and when that passes the screen calls `reconcile` again.
      if (_disposed ||
          !_holding ||
          !_c.read(capabilityControllerProvider).resolution(Feature.vad).usable)
        return;
      final thresholds = _c.read(thresholdsConfigProvider);
      final limits = _c.read(limitsConfigProvider);
      final vadModel = await _c.read(vadResourceProvider).acquire();
      Future<TurnDetector> Function()? detector;
      if (_featureOk(Feature.turnDetector)) {
        final pending = _c.read(turnDetectorResourceProvider).acquire();
        pending.ignore();
        detector = () => pending;
      }
      if (_disposed || !_holding) {
        _c.read(vadResourceProvider).release();
        if (detector != null) _c.read(turnDetectorResourceProvider).release();
        return;
      }
      final voice = VoiceTurnController(
        vad: VadPipeline(
          model: vadModel,
          gate: SileroSpeechGate(
            threshold: thresholds.vad.threshold,
            minSpeechMs: thresholds.vad.minSpeechMs,
            minSilenceMs: thresholds.vad.minSilenceMs,
          ),
          onWindowOk: () => _c
              .read(capabilityControllerProvider.notifier)
              .reportSuccess(Feature.vad),
        ),
        timings: TurnTimings(
          fallbackSilence: Duration(
            milliseconds: thresholds.turnDetector.fallbackSilenceMs,
          ),
          unfinishedTimeout: Duration(
            milliseconds: thresholds.turnDetector.unfinishedTimeoutMs,
          ),
          vadSilence: Duration(milliseconds: thresholds.vad.minSilenceMs),
          maxTurn: Duration(seconds: limits.turnMaxSeconds),
          detectorThreshold: thresholds.turnDetector.threshold,
        ),
        openDetector: detector,
        onDetectorFailure: () => unawaited(
          _c
              .read(capabilityControllerProvider.notifier)
              .reportFailure(Feature.turnDetector),
        ),
        onDetectorSuccess: () => _c
            .read(capabilityControllerProvider.notifier)
            .reportSuccess(Feature.turnDetector),
        onVadFailure: () => unawaited(
          _c
              .read(capabilityControllerProvider.notifier)
              .reportFailure(Feature.vad),
        ),
      );
      final pipeline = TurnPipeline(
        voice: voice,
        captureFrame: capture.frame,
        boardRevision: () => board.committedState.revision,
        boardChanges: board.studentApplied.map((_) {}),
        createEncoder: _c.read(turnVideoEncoderFactoryProvider),
        createSpool: spool.createTurnSpool,
        writer: writer,
        encoderAvailable: () => _featureOk(Feature.videoEncoder),
        ceilingBytes: () => _c.read(limitsConfigProvider).turnVideoMaxBytes,
        extras: () => (
          uploads: [for (final u in uploads.value) u.prepared.info],
          interruption: tutor.interruptionContext,
        ),
        onEncoderFailure: () => unawaited(
          _c
              .read(capabilityControllerProvider.notifier)
              .reportFailure(Feature.videoEncoder),
        ),
        onEncoderSuccess: () => _c
            .read(capabilityControllerProvider.notifier)
            .reportSuccess(Feature.videoEncoder),
      );
      // The VAD model is shared and kept warm between sessions: start from a fresh recurrent state.
      await voice.reset();
      _voiceController = voice;
      _pipeline = pipeline;
      _voice.current = voice;
      _subs
        ..add(pipeline.outcomes.listen(_onOutcome))
        ..add(voice.signals.listen(_onSignal))
        ..add(voice.states.listen((s) => turnState.value = s));
      final mic = _c.read(microphoneProvider);
      _subs.add(mic.audio.listen(voice.addAudio));
      await mic.open(muted: muted.value);
      voiceStartFailed.value = false;
    } on Object catch (e, s) {
      AppLog.error(LogCode.voiceStartFailed, error: e, stackTrace: s);
      voiceStartFailed.value = true;
      await _stopVoice();
    } finally {
      _voiceStarting = false;
      if (!_disposed) voicePreparing.value = false;
    }
  }

  void _onOutcome(TurnOutcome outcome) {
    if (outcome is TurnRejected) rejection.value = outcome.reason;
    _outcomes.add(outcome);
  }

  void _onSignal(TurnSignal signal) {
    if (signal is TurnStarted) rejection.value = null;
    _signals.add(signal);
  }

  Future<void> _stopVoice() =>
      _voiceStop ??= _doStopVoice().whenComplete(() => _voiceStop = null);

  Future<void> _doStopVoice() async {
    final voice = _voiceController;
    if (voice == null) return;
    _voiceController = null;
    _voice.current = null;
    await _c.read(microphoneProvider).close();
    // Streams of the voice stack end with it; the long-lived subscriptions stay.
    await _pipeline?.dispose();
    _pipeline = null;
    await voice.dispose();
    turnState.value = TurnState.idle;
    _c.read(vadResourceProvider).release();
    if (_featureOk(Feature.turnDetector))
      _c.read(turnDetectorResourceProvider).release();
  }

  Future<void> setMuted(bool value) async {
    muted.value = value;
    _voiceController?.setMuted(value);
    if (_voiceController != null) {
      await _c.read(microphoneProvider).setMuted(value);
    } else if (!value) {
      // Unmuting while voice is not running tries to start it, so the button is never a no-op.
      await _startVoice();
    }
  }

  /// Tries to start voice again after a failed start (the banner's Retry).
  Future<void> retryVoice() => _startVoice();

  // ---- uploads ----

  /// Adds a file to the grid. Throws [UploadException] with the reason (Requirement 28).
  Future<void> addUpload(PickedUpload file) async {
    _uploads.validate(file, alreadyChosen: uploads.value.length);
    final limits = _c.read(limitsConfigProvider);
    final all = [...uploads.value.map((u) => u.picked), file];
    // The video window of the turn shares the request budget with the files.
    final reserved =
        _c.read(thresholdsConfigProvider).transcriptionThreshold *
        limits.turnVideoMaxBytes;
    final prepared = await _uploads.prepare(all, reservedBytes: reserved);
    uploads.value = [
      for (var i = 0; i < all.length; i++) ChosenUpload(all[i], prepared[i]),
    ];
  }

  void removeUpload(int index) {
    final next = [...uploads.value]..removeAt(index);
    uploads.value = next;
  }

  List<PromptPart> _takeAttachments() {
    final parts = [for (final u in uploads.value) u.prepared.part];
    uploads.value = const [];
    return parts;
  }

  // ---- lifecycle ----

  /// The app goes to the background or the screen closes: whatever the board changed is written now.
  Future<void> flush() => journal.flushNow();

  /// The app goes to the background (`paused` or `inactive`): the journal writes what changed and playback suspends.
  /// The microphone and the lease are released by their own lifecycle listeners.
  Future<void> onBackground() async {
    await tutor.pauseForBackground();
    await flush();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _stopVoice();
    for (final s in _subs) {
      await s.cancel();
    }
    await tutor.dispose();
    await journal.dispose();
    await _fallbacks.dispose();
    await _localSpeech.dispose();
    await _pipeline?.dispose();
    await _outcomes.close();
    await _signals.close();
    await _studentInk.close();
    caption.dispose();
    captionsOn.dispose();
    muted.dispose();
    voiceStartFailed.dispose();
    voicePreparing.dispose();
    voiceVariant.dispose();
    turnState.dispose();
    rejection.dispose();
    uploads.dispose();
  }
}

/// A file in the upload grid, with what will be sent.
class ChosenUpload {
  final PickedUpload picked;
  final PreparedUpload prepared;
  const ChosenUpload(this.picked, this.prepared);
}
