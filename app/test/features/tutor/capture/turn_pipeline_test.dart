import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_event_repository.dart';

class _Voice implements TurnVoiceDriver {
  final StreamController<TurnSignal> controller = StreamController.broadcast(sync: true);
  final List<String> calls = [];
  @override
  Stream<TurnSignal> get signals => controller.stream;
  @override
  void boardChanged() => calls.add('board');
  @override
  void sendStarted() => calls.add('send');
  @override
  void turnDone() => calls.add('done');
}

/// Records the steps; the output size per tier is configurable.
class _Encoder implements TurnVideoEncoder {
  static final List<_Encoder> created = [];
  final Map<EncoderTier, int> sizes;
  final bool failOnAppend;
  EncoderTierSpec? tier;
  final List<int> frameTags = []; // first byte of each frame
  final List<int> frameLengths = [];
  final List<int> audioTags = [];
  bool aborted = false;
  _Encoder(this.sizes, {this.failOnAppend = false}) {
    created.add(this);
  }

  @override
  Future<void> setup(EncoderTierSpec tier) async => this.tier = tier;
  @override
  Future<void> appendVideoFrame(Uint8List rgba) async {
    if (failOnAppend) throw const EncoderException('encoder_failed');
    expect(rgba.length, tier!.frameBytes);
    frameTags.add(rgba[0]);
    frameLengths.add(rgba.length);
  }

  @override
  Future<void> appendAudioFrame(Uint8List pcm) async {
    expect(pcm.length, TurnAudioFormat.bytesPerSecond);
    audioTags.add(pcm[0]);
  }

  @override
  Future<Uint8List> finish() async => Uint8List(sizes[tier!.tier] ?? 1000);
  @override
  Future<void> abort() async => aborted = true;
}

class _Rig {
  final voice = _Voice();
  final repo = FakeEventRepository();
  final boardChanges = StreamController<void>.broadcast(sync: true);
  var frameTag = 0;
  var available = true;
  var ceiling = 921600;
  final outcomes = <TurnOutcome>[];
  var encoderFailures = 0;
  Map<EncoderTier, int> sizes = const {};
  bool failOnAppend = false;
  late final TurnPipeline pipeline = TurnPipeline(
    voice: voice,
    captureFrame: () async {
      final rgba = Uint8List(BoardCapture.frameBytes)..[0] = frameTag;
      return CapturedFrame(rgba, frameTag, reused: false);
    },
    boardRevision: () => 7,
    boardChanges: boardChanges.stream,
    createEncoder: () => _Encoder(sizes, failOnAppend: failOnAppend),
    createSpool: () async => MemoryTurnSpool(),
    writer: SessionEventWriter(
      events: repo,
      sessionId: 's',
      ownerId: 'u',
      deviceId: 'd',
      sinceStart: () => Duration.zero,
    ),
    encoderAvailable: () => available,
    ceilingBytes: () => ceiling,
    onEncoderFailure: () => encoderFailures++,
  )..outcomes.listen(outcomes.add);

  /// One chunk of [seconds] of audio whose bytes all equal [tag].
  static Uint8List audio(double seconds, int tag) =>
      Uint8List((seconds * 32000).round())..fillRange(0, (seconds * 32000).round(), tag);
}

void main() {
  setUp(_Encoder.created.clear);

  /// Starts a turn with 0.5 s of pre-roll, then sends one second of audio per second, [seconds] times, changing
  /// the board frame tag every second.
  void speak(FakeAsync async, _Rig r, List<double> chunks) {
    r.pipeline;
    r.voice.controller.add(TurnStarted(_Rig.audio(0.5, 1)));
    async.flushMicrotasks();
    var tag = 2;
    for (final c in chunks) {
      r.frameTag = tag;
      async.elapse(Duration(milliseconds: (c * 1000).round()));
      r.voice.controller.add(TurnAudio(_Rig.audio(c, tag)));
      tag++;
    }
  }

  test('a turn streams paired steps, ends with the final frame, persists both events, then reports ready', () {
    fakeAsync((async) {
      final r = _Rig();
      speak(async, r, [1, 1]); // 0.5 + 2 = 2.5 s
      r.frameTag = 99; // the board when the turn ends
      r.voice.controller.add(const TurnFinalized(FinalizeReason.detectorComplete));
      async.elapse(const Duration(seconds: 1));

      final encoder = _Encoder.created.single;
      expect(encoder.tier, EncoderTierSpec.t0);
      expect(encoder.audioTags.length, 3); // ceil(2.5 s)
      expect(encoder.frameTags.length, 3);
      expect(encoder.frameTags.last, 99); // the final frame
      expect(encoder.frameTags.first, 0); // the frame captured at the start
      final ready = r.outcomes.single as TurnReady;
      expect(ready.seq, 1);
      expect(ready.tier, EncoderTier.t0);
      expect(ready.durationMs, 2500);
      expect(r.voice.calls, ['send']);
      final docs = r.repo.sorted;
      expect(docs.map((d) => d.id), ['0000000001', '0000000001-00']);
      final meta = docs.first.payload as StudentTurnPayload;
      expect([meta.durationMs, meta.boardRevision, meta.tier], [2500, 7, EncoderTier.t0]);
      expect((docs.last.payload as TurnVideoPayload).video.length, 1000);
    });
  });

  test('too large at T0 re-encodes from the spool at T1, and T2 frames are downscaled', () {
    fakeAsync((async) {
      final r = _Rig()..sizes = {EncoderTier.t0: 2000000, EncoderTier.t1: 2000000, EncoderTier.t2: 500};
      speak(async, r, [1, 0.3]);
      r.voice.controller.add(const TurnFinalized(FinalizeReason.detectorComplete));
      async.elapse(const Duration(seconds: 1));
      expect(_Encoder.created.map((e) => e.tier!.tier), [EncoderTier.t0, EncoderTier.t1, EncoderTier.t2]);
      final t0 = _Encoder.created[0], t1 = _Encoder.created[1], t2 = _Encoder.created[2];
      expect(t1.audioTags, t0.audioTags);
      expect(t1.frameTags, t0.frameTags);
      expect(t2.frameLengths.toSet(), {480 * 360 * 4});
      expect((r.outcomes.single as TurnReady).tier, EncoderTier.t2);
      expect((r.repo.sorted.first.payload as StudentTurnPayload).tier, EncoderTier.t2);
    });
  });

  test('a turn too large at every tier is not sent and listening resumes', () {
    fakeAsync((async) {
      final r = _Rig()..sizes = {EncoderTier.t0: 2000000, EncoderTier.t1: 2000000, EncoderTier.t2: 2000000};
      speak(async, r, [1]);
      r.voice.controller.add(const TurnFinalized(FinalizeReason.maxLength));
      async.elapse(const Duration(seconds: 1));
      expect((r.outcomes.single as TurnRejected).reason, TurnRejection.tooLarge);
      expect(r.repo.docs, isEmpty);
      expect(r.voice.calls, ['done']);
    });
  });

  test('without a usable encoder no turn is captured or sent', () {
    fakeAsync((async) {
      final r = _Rig()..available = false;
      speak(async, r, [1]);
      r.voice.controller.add(const TurnFinalized(FinalizeReason.detectorComplete));
      async.elapse(const Duration(seconds: 1));
      expect(_Encoder.created, isEmpty);
      expect((r.outcomes.single as TurnRejected).reason, TurnRejection.unsupported);
      expect(r.voice.calls, ['done']);
    });
  });

  test('an encoder failure rejects the turn and is reported to the capability service', () {
    fakeAsync((async) {
      final r = _Rig()..failOnAppend = true;
      speak(async, r, [1, 1]);
      r.voice.controller.add(const TurnFinalized(FinalizeReason.detectorComplete));
      async.elapse(const Duration(seconds: 1));
      expect((r.outcomes.single as TurnRejected).reason, TurnRejection.encoderFailed);
      expect(r.encoderFailures, 1);
      expect(_Encoder.created.single.aborted, isTrue);
      expect(r.repo.docs, isEmpty);
    });
  });

  test('a discarded turn aborts the encoder and writes nothing; board changes reach the voice side', () {
    fakeAsync((async) {
      final r = _Rig();
      speak(async, r, [1]);
      r.boardChanges.add(null);
      r.voice.controller.add(const TurnDiscarded());
      async.elapse(const Duration(seconds: 1));
      expect(_Encoder.created.single.aborted, isTrue);
      expect(r.outcomes, isEmpty);
      expect(r.repo.docs, isEmpty);
      expect(r.voice.calls, ['board']);
    });
  });

  test('a short turn still has one full step and the frame sampler stops', () {
    fakeAsync((async) {
      final r = _Rig();
      r.pipeline;
      r.voice.controller.add(TurnStarted(Uint8List(0)));
      async.flushMicrotasks();
      r.voice.controller.add(const TurnFinalized(FinalizeReason.mute, hasSpeech: false));
      async.elapse(const Duration(seconds: 1));
      expect(_Encoder.created.single.audioTags.length, 1);
      expect((r.outcomes.single as TurnReady).hasSpeech, isFalse);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
