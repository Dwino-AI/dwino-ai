import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/silero_speech_gate.dart' as gate;
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';
import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';
import 'package:dwino_ai/features/tutor/voice/turn_status.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

class _Detector implements TurnDetector {
  bool complete;
  bool fail = false;
  int calls = 0;
  int lastSamples = 0;
  _Detector(this.complete);
  @override
  Future<double> probability(Float32List audio, {int sampleRate = 16000}) async {
    calls++;
    lastSamples = audio.length;
    if (fail) throw StateError('x');
    return complete ? 0.9 : 0.1;
  }

  @override
  Future<void> dispose() async {}
}

/// Model driven by a script; each window consumes one probability.
class _ScriptModel implements VadModel {
  final List<double> script;
  int i = 0;
  _ScriptModel(this.script);
  @override
  Future<double> probability(Float32List window) async => i < script.length ? script[i++] : 0.0;
  @override
  Future<void> reset() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  group('TurnStateMachine', () {
    late TurnStateMachine m;
    setUp(() => m = TurnStateMachine());

    test('a turn starts only on speech', () {
      expect(m.handle(const SilenceReached()), isEmpty);
      expect(m.handle(const UnfinishedTimeout()), isEmpty);
      expect(m.handle(const DetectorVerdict(complete: true)), isEmpty);
      expect(m.state, TurnState.idle);
      expect(m.handle(const SpeechDetected()), [isA<BeginTurn>()]);
      expect(m.state, TurnState.capturing);
    });

    test('silence asks the detector; incomplete keeps the same turn open and arms the timeout', () {
      m.handle(const SpeechDetected());
      expect(m.handle(const SilenceReached()), [isA<RequestJudgement>()]);
      expect(m.state, TurnState.judging);
      expect(m.handle(const DetectorVerdict(complete: false)), [isA<StartUnfinishedTimer>()]);
      expect(m.state, TurnState.capturing);
    });

    test('complete finalises exactly once', () {
      m.handle(const SpeechDetected());
      m.handle(const SilenceReached());
      final effects = m.handle(const DetectorVerdict(complete: true));
      expect(effects.whereType<FinalizeTurn>().single.reason, FinalizeReason.detectorComplete);
      expect(m.state, TurnState.finalizing);
      expect(m.handle(const DetectorVerdict(complete: true)), isEmpty);
      expect(m.handle(const UnfinishedTimeout()), isEmpty);
      expect(m.handle(const MaxTurnReached()), isEmpty);
    });

    test('speech resuming cancels the timeout and a late verdict is ignored', () {
      m.handle(const SpeechDetected());
      m.handle(const SilenceReached());
      expect(m.handle(const SpeechDetected()), [isA<CancelUnfinishedTimer>()]);
      expect(m.state, TurnState.capturing);
      expect(m.handle(const DetectorVerdict(complete: true)), isEmpty);
      expect(m.state, TurnState.capturing);
    });

    test('the safeguards finalise', () {
      m.handle(const SpeechDetected());
      expect(
        m.handle(const UnfinishedTimeout()).whereType<FinalizeTurn>().single.reason,
        FinalizeReason.unfinishedTimeout,
      );
      m.handle(const TurnDone());
      m.handle(const SpeechDetected());
      expect(m.handle(const MaxTurnReached()).whereType<FinalizeTurn>().single.reason, FinalizeReason.maxLength);
    });

    test('mute during a turn sends it when speech exists', () {
      m.handle(const SpeechDetected());
      expect(m.handle(const MuteChanged(true)).whereType<FinalizeTurn>().single.reason, FinalizeReason.mute);
    });

    test('a tentative turn without speech or board change is discarded silently', () {
      m.handle(const SpeechDetected(confirmed: false));
      final effects = m.handle(const MuteChanged(true));
      expect(effects.whereType<DiscardTurn>(), hasLength(1));
      expect(effects.whereType<FinalizeTurn>(), isEmpty);
      expect(m.state, TurnState.idle);
    });

    test('a board change keeps a speechless turn alive', () {
      m.handle(const SpeechDetected(confirmed: false));
      m.handle(const BoardChanged());
      expect(m.handle(const UnfinishedTimeout()).whereType<FinalizeTurn>(), hasLength(1));
    });

    test('muted: speech is ignored; unmuted: listening again', () {
      m.handle(const MuteChanged(true));
      expect(m.handle(const SpeechDetected()), isEmpty);
      m.handle(const MuteChanged(false));
      expect(m.handle(const SpeechDetected()), [isA<BeginTurn>()]);
    });

    test('only one turn at a time: speech during sending or thinking starts nothing', () {
      m.handle(const SpeechDetected());
      m.handle(const MaxTurnReached());
      expect(m.handle(const SpeechDetected()), isEmpty);
      m.handle(const SendStarted());
      expect(m.state, TurnState.sending);
      expect(m.handle(const SpeechDetected()), isEmpty);
      m.handle(const ReplyStarted());
      expect(m.state, TurnState.thinking);
      expect(m.handle(const SpeechDetected()), isEmpty);
      m.handle(const TurnDone());
      expect(m.state, TurnState.idle);
      expect(m.handle(const SpeechDetected()), [isA<BeginTurn>()]);
    });
  });

  group('VoiceTurnController', () {
    // 32 ms per window; 512 samples = 1024 bytes.
    Uint8List windowBytes() => Uint8List(1024);

    VoiceTurnController make(FakeAsync async, List<double> script, {_Detector? detector, TurnTimings? timings}) {
      final vad = VadPipeline(model: _ScriptModel(script), gate: gate.SileroSpeechGate(minSilenceMs: 500));
      return VoiceTurnController(
        vad: vad,
        timings: timings ?? const TurnTimings(),
        openDetector: detector == null ? null : () async => detector,
      );
    }

    void feed(FakeAsync async, VoiceTurnController c, int windows) {
      for (var i = 0; i < windows; i++) {
        c.addAudio(windowBytes());
        async.flushMicrotasks();
      }
    }

    // 10 voiced windows (320 ms), then silence.
    final speechThenSilence = [for (var i = 0; i < 10; i++) 0.9, for (var i = 0; i < 80; i++) 0.0];

    test('speech then 0.5 s silence then a complete verdict finalises once with the pre-roll', () {
      fakeAsync((async) {
        final detector = _Detector(true);
        final c = make(async, speechThenSilence, detector: detector);
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 60);
        async.flushMicrotasks();
        expect(signals.whereType<TurnStarted>(), hasLength(1));
        expect(signals.whereType<TurnAudio>(), isNotEmpty);
        final started = signals.whereType<TurnStarted>().single;
        expect(started.preRoll.length, lessThanOrEqualTo(16000)); // 500 ms of PCM16
        expect(detector.calls, 1);
        expect(signals.whereType<TurnFinalized>().single.reason, FinalizeReason.detectorComplete);
        expect(c.state, TurnState.finalizing);
        c.sendStarted();
        c.replyStarted();
        c.turnDone();
        expect(c.state, TurnState.idle);
      });
    });

    test('an incomplete verdict keeps the turn open, is judged again after each pause and ends after 4 verdicts', () {
      fakeAsync((async) {
        final detector = _Detector(false);
        final c = make(async, speechThenSilence, detector: detector);
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 60);
        expect(c.state, TurnState.capturing);
        expect(signals.whereType<TurnFinalized>(), isEmpty);
        expect(detector.calls, 1);
        async.elapse(const Duration(milliseconds: 501));
        async.flushMicrotasks();
        expect(detector.calls, 2, reason: 'judged again after another 500 ms of silence');
        async.elapse(const Duration(seconds: 3));
        async.flushMicrotasks();
        expect(detector.calls, 4);
        expect(signals.whereType<TurnFinalized>().single.reason, FinalizeReason.unfinishedTimeout);
      });
    });

    test('without a detector the turn ends 1.2 s after the last speech', () {
      fakeAsync((async) {
        final c = make(async, speechThenSilence);
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 60);
        expect(c.state, TurnState.judging);
        async.elapse(const Duration(milliseconds: 699));
        expect(signals.whereType<TurnFinalized>(), isEmpty);
        async.elapse(const Duration(milliseconds: 2));
        expect(signals.whereType<TurnFinalized>(), hasLength(1));
      });
    });

    test('a detector error falls back to the silence timeout and is reported', () {
      fakeAsync((async) {
        var failures = 0;
        final detector = _Detector(true)..fail = true;
        final vad = VadPipeline(
          model: _ScriptModel(speechThenSilence),
          gate: gate.SileroSpeechGate(minSilenceMs: 500),
        );
        final c = VoiceTurnController(
          vad: vad,
          openDetector: () async => detector,
          onDetectorFailure: () => failures++,
        );
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 60);
        async.elapse(const Duration(milliseconds: 800));
        expect(failures, 1);
        expect(signals.whereType<TurnFinalized>(), hasLength(1));
      });
    });

    test('the maximum turn length finalises a turn that never stops', () {
      fakeAsync((async) {
        final c = make(async, List.filled(2000, 0.9), timings: const TurnTimings(maxTurn: Duration(seconds: 2)));
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 20);
        async.elapse(const Duration(seconds: 2));
        expect(signals.whereType<TurnFinalized>().single.reason, FinalizeReason.maxLength);
      });
    });

    test('muting during a turn finalises it once', () {
      fakeAsync((async) {
        final c = make(async, List.filled(2000, 0.9));
        final signals = <TurnSignal>[];
        c.signals.listen(signals.add);
        feed(async, c, 20);
        c.setMuted(true);
        c.setMuted(true);
        async.flushMicrotasks();
        expect(signals.whereType<TurnFinalized>().single.reason, FinalizeReason.mute);
        expect(c.muted, isTrue);
      });
    });
  });

  group('turn indicator', () {
    test('mapping', () {
      TurnIndicator f(TurnState t, {bool muted = false, MicState mic = MicState.listening}) =>
          turnIndicatorOf(t, muted: muted, mic: mic);
      expect(f(TurnState.idle), TurnIndicator.listening);
      expect(f(TurnState.idle, muted: true, mic: MicState.idle), TurnIndicator.muted);
      expect(f(TurnState.idle, mic: MicState.permissionDenied), TurnIndicator.unavailable);
      // Unmuted with no microphone open (voice not started or not available) is not "Microphone off".
      expect(f(TurnState.idle, mic: MicState.closed), TurnIndicator.unavailable);
      expect(f(TurnState.idle, muted: true, mic: MicState.closed), TurnIndicator.muted);
      expect(f(TurnState.capturing), TurnIndicator.capturing);
      expect(f(TurnState.judging), TurnIndicator.capturing);
      expect(f(TurnState.finalizing), TurnIndicator.sending);
      expect(f(TurnState.sending, muted: true), TurnIndicator.sending);
      expect(f(TurnState.thinking), TurnIndicator.thinking);
    });
  });
}
