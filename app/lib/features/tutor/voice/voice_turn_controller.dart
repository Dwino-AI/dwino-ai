// Carries out the effects of the [TurnStateMachine] for one session screen (Requirement 22). It connects the
// microphone, the VAD, the Turn_Detector and the timers, and publishes what happened as [TurnSignal]s for the turn
// pipeline (task 19.4). It owns no encoder and sends nothing.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/features/tutor/voice/pre_roll_buffer.dart';
import 'package:dwino_ai/features/tutor/voice/rechunker.dart';
import 'package:dwino_ai/features/tutor/voice/silero_speech_gate.dart' as gate;
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';
import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';

sealed class TurnSignal {
  const TurnSignal();
}

/// A turn began. [preRoll] is the 500 ms of audio before the detection, PCM16 little-endian at 16 kHz.
final class TurnStarted extends TurnSignal {
  final Uint8List preRoll;
  const TurnStarted(this.preRoll);
}

/// Microphone audio of the open turn, PCM16 little-endian at 16 kHz.
final class TurnAudio extends TurnSignal {
  final Uint8List pcm;
  const TurnAudio(this.pcm);
}

/// The turn ended and must be encoded and sent exactly once.
final class TurnFinalized extends TurnSignal {
  final FinalizeReason reason;

  /// Whether the VAD confirmed speech in the turn. A turn without speech is sent only for a board change.
  final bool hasSpeech;
  const TurnFinalized(this.reason, {this.hasSpeech = true});
}

/// The turn had no speech and no board change: nothing is sent.
final class TurnDiscarded extends TurnSignal {
  const TurnDiscarded();
}

/// What the controller needs from the Remote_Config thresholds.
class TurnTimings {
  /// Silence that ends the turn when the Turn_Detector is unavailable (default 1200 ms).
  final Duration fallbackSilence;

  /// Time without speech after which an unfinished turn is finalised (default 4 s), counted from the last speech.
  final Duration unfinishedTimeout;

  /// After an unfinished verdict the detector judges again each time the silence has lasted [vadSilence] again, at
  /// most this many times. The turn then ends at the next pause, whatever the detector says.
  final int maxUnfinishedChecks;

  /// Silence the VAD waits for before it reports the end of speech (default 0.5 s).
  final Duration vadSilence;
  final Duration maxTurn;
  final double detectorThreshold;

  const TurnTimings({
    this.fallbackSilence = const Duration(milliseconds: 1200),
    this.unfinishedTimeout = const Duration(seconds: 4),
    this.maxUnfinishedChecks = 4,
    this.vadSilence = const Duration(milliseconds: 500),
    this.maxTurn = const Duration(seconds: 45),
    this.detectorThreshold = 0.5,
  });
}

/// What the turn pipeline needs from the voice side: the turn signals and the state transitions it reports back.
abstract interface class TurnVoiceDriver {
  Stream<TurnSignal> get signals;
  void boardChanged();
  void sendStarted();
  void turnDone();
}

class VoiceTurnController implements TurnVoiceDriver {
  final VadPipeline vad;
  final TurnTimings timings;

  /// Null when the Turn_Detector is unavailable: the turn then ends after [TurnTimings.fallbackSilence].
  final Future<TurnDetector> Function()? openDetector;
  final void Function()? onDetectorFailure;
  final void Function()? onDetectorSuccess;

  /// A VAD window failed. Not a Turn_Detector failure: the two are separate features.
  final void Function()? onVadFailure;

  VoiceTurnController({
    required this.vad,
    this.timings = const TurnTimings(),
    this.openDetector,
    this.onDetectorFailure,
    this.onDetectorSuccess,
    this.onVadFailure,
  }) {
    _vadSubscription = vad.events.listen(_onVad, onError: (Object _) => onVadFailure?.call());
  }

  final TurnStateMachine _machine = TurnStateMachine();
  final Rechunker _rechunker = Rechunker();
  final PreRollBuffer _preRoll = PreRollBuffer();
  // The detector reads at most the last 8 s of the turn.
  final PreRollBuffer _turnRing = PreRollBuffer(length: const Duration(seconds: 8));
  final StreamController<TurnSignal> _signals = StreamController.broadcast();
  final StreamController<TurnState> _states = StreamController.broadcast();
  late final StreamSubscription<gate.SpeechEvent> _vadSubscription;

  Timer? _maxTimer;
  Timer? _unfinishedTimer;
  Timer? _fallbackTimer;
  Timer? _recheckTimer;
  int _unfinishedChecks = 0;
  int _judgement = 0;

  /// Time since the current turn began, for the logs.
  final Stopwatch _turnWatch = Stopwatch();
  bool _closed = false;

  @override
  Stream<TurnSignal> get signals => _signals.stream;
  Stream<TurnState> get states => _states.stream;
  TurnState get state => _machine.state;
  bool get muted => _machine.muted;

  /// Speech samples of the current run, for the 300 ms barge-in rule of the playback engine.
  int get voicedSamples => vad.voicedSamples;

  /// Speech events for the playback engine's barge-in, shared with the turn logic.
  Stream<gate.SpeechEvent> get speechEvents => vad.events;

  /// Feed microphone chunks here (PCM16 little-endian, 16 kHz mono).
  void addAudio(Uint8List pcm) {
    if (_closed) return;
    _preRoll.addBytes(pcm);
    _rechunker.addBytes(pcm, vad.add);
    if (_machine.capturingOrJudging) {
      _turnRing.addBytes(pcm);
      _signals.add(TurnAudio(pcm));
    }
  }

  void setMuted(bool muted) => _apply(MuteChanged(muted));

  /// The Whiteboard changed (any accepted operation).
  @override
  void boardChanged() => _apply(const BoardChanged());

  @override
  void sendStarted() => _apply(const SendStarted());
  void replyStarted() => _apply(const ReplyStarted());

  /// The turn is over; the controller listens again.
  @override
  void turnDone() => _apply(const TurnDone());

  /// A new microphone session: forgets partial audio and the model state.
  Future<void> reset() async {
    _cancelTimers();
    _rechunker.reset();
    _preRoll.clear();
    _turnRing.clear();
    await vad.reset();
  }

  void _onVad(gate.SpeechEvent event) {
    switch (event) {
      case gate.SpeechStart():
        _apply(const SpeechDetected());
      case gate.SpeechEnd():
        _apply(const SilenceReached());
    }
  }

  void _apply(TurnEvent event) {
    if (_closed) return;
    final before = _machine.state;
    for (final effect in _machine.handle(event)) {
      _run(effect);
    }
    if (_machine.state != before) {
      _states.add(_machine.state);
      AppLog.info(
        LogCode.turnStateChanged,
        detail:
            'Turn state ${before.name} -> ${_machine.state.name} on ${event.runtimeType}, '
            '${_turnWatch.elapsedMilliseconds} ms after the turn began; '
            'VAD backlog ${vad.pending} windows (about ${vad.pending * 32} ms behind the microphone)',
      );
    }
  }

  void _run(TurnEffect effect) {
    switch (effect) {
      case BeginTurn():
        _turnWatch
          ..reset()
          ..start();
        _unfinishedChecks = 0;
        _turnRing.clear();
        final snapshot = _preRoll.snapshot();
        _turnRing.addSamples(snapshot);
        _signals.add(TurnStarted(Uint8List.view(snapshot.buffer, snapshot.offsetInBytes, snapshot.lengthInBytes)));
        _maxTimer?.cancel();
        _maxTimer = Timer(timings.maxTurn, () => _apply(const MaxTurnReached()));
      case CancelUnfinishedTimer():
        _unfinishedTimer?.cancel();
        _unfinishedTimer = null;
        _recheckTimer?.cancel();
        _recheckTimer = null;
        _unfinishedChecks = 0;
        _fallbackTimer?.cancel();
        _fallbackTimer = null;
        _judgement++; // A verdict still being computed is stale now.
      case StartUnfinishedTimer():
        // The pause may be mid-thought, so the detector judges again after each further stretch of silence (the
        // VAD does not report the same silence twice). The turn ends after [maxUnfinishedChecks] unfinished
        // verdicts, or when [unfinishedTimeout] has passed since the last speech, whichever comes first.
        _unfinishedChecks++;
        final remaining = timings.unfinishedTimeout - timings.vadSilence;
        _unfinishedTimer ??= Timer(
          remaining.isNegative ? Duration.zero : remaining,
          () => _apply(const UnfinishedTimeout()),
        );
        final last = _unfinishedChecks >= timings.maxUnfinishedChecks;
        _recheckTimer?.cancel();
        _recheckTimer = Timer(
          timings.vadSilence,
          () => _apply(last ? const UnfinishedTimeout() : const SilenceReached()),
        );
      case RequestJudgement():
        unawaited(_judge());
      case FinalizeTurn(:final reason):
        _cancelTimers();
        _signals.add(TurnFinalized(reason, hasSpeech: _machine.hasSpeech));
      case DiscardTurn():
        _cancelTimers();
        _signals.add(const TurnDiscarded());
    }
  }

  Future<void> _judge() async {
    final id = ++_judgement;
    final open = openDetector;
    if (open == null) return _fallbackVerdict(id);
    final watch = Stopwatch()..start();
    try {
      final detector = await open();
      final openedMs = watch.elapsedMilliseconds;
      final pcm = _turnRing.snapshot();
      final audio = Float32List(pcm.length);
      for (var i = 0; i < pcm.length; i++) {
        audio[i] = pcm[i] / 32768.0;
      }
      final probability = await detector.probability(audio);
      final complete = isTurnComplete(probability, threshold: timings.detectorThreshold);
      AppLog.info(
        LogCode.turnJudged,
        detail:
            'Turn detector judged the turn ${complete ? 'complete' : 'unfinished'} '
            '(probability=${probability.toStringAsFixed(3)}, threshold=${timings.detectorThreshold}, '
            'audio=${(audio.length / 16000).toStringAsFixed(1)} s, open=$openedMs ms, '
            'total=${watch.elapsedMilliseconds} ms${id != _judgement ? ', stale: speech resumed' : ''}). '
            'If unfinished, the turn is sent after ${timings.unfinishedTimeout.inMilliseconds} ms without speech.',
      );
      onDetectorSuccess?.call();
      if (id != _judgement) return;
      _apply(DetectorVerdict(complete: complete));
    } catch (e, s) {
      AppLog.warning(
        LogCode.turnDetectorFailed,
        error: e,
        stackTrace: s,
        detail:
            'Turn detector failed after ${watch.elapsedMilliseconds} ms; ending the turn after '
            '${timings.fallbackSilence.inMilliseconds} ms of silence instead',
      );
      onDetectorFailure?.call();
      if (id == _judgement) _fallbackVerdict(id);
    }
  }

  /// Without a usable detector the turn ends after the fallback silence (1.2 s), of which the VAD already waited 1 s.
  void _fallbackVerdict(int id) {
    final remaining = timings.fallbackSilence - timings.vadSilence;
    _fallbackTimer?.cancel();
    _fallbackTimer = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      if (id == _judgement) _apply(const DetectorVerdict(complete: true));
    });
  }

  void _cancelTimers() {
    _maxTimer?.cancel();
    _unfinishedTimer?.cancel();
    _fallbackTimer?.cancel();
    _recheckTimer?.cancel();
    _maxTimer = _unfinishedTimer = _fallbackTimer = _recheckTimer = null;
    _unfinishedChecks = 0;
  }

  Future<void> dispose() async {
    _closed = true;
    _cancelTimers();
    await _vadSubscription.cancel();
    await _signals.close();
    await _states.close();
  }
}
