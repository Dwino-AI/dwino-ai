// ignore_for_file: prefer_initializing_formals
// Turns the voice signals, board frames and the encoder into persisted Student_Turns (Requirement 20.4, 20.8,
// 22, 23). The pipeline streams the turn into the encoder at the top tier while it is captured, re-encodes from
// the spool at a lower tier only when the result is too large, persists metadata and video in one batch, and only
// then reports the turn ready to send. It never calls a model.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/features/tutor/capture/board_capture.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/frame_sampler.dart';
import 'package:dwino_ai/features/tutor/capture/quality_ladder.dart';
import 'package:dwino_ai/features/tutor/capture/spool/turn_spool.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';

/// Files and interruption data that ride on the next turn (filled by the upload and playback features).
typedef TurnExtras = ({List<UploadInfo> uploads, InterruptionContext? interruption});

sealed class TurnOutcome {
  const TurnOutcome();
}

/// A turn is persisted (in the local cache) and ready to send. [acked] completes when the server accepted it.
final class TurnReady extends TurnOutcome {
  final int seq;
  final Uint8List video;
  final EncoderTier tier;
  final int durationMs;
  final bool hasSpeech;
  final TurnExtras extras;
  final Future<void> acked;
  const TurnReady({
    required this.seq,
    required this.video,
    required this.tier,
    required this.durationMs,
    required this.hasSpeech,
    required this.extras,
    required this.acked,
  });
}

enum TurnRejection {
  /// This browser or device cannot record video turns (Requirement 23.6).
  unsupported,

  /// Even the lowest tier is above the size ceiling (Requirement 23.5).
  tooLarge,

  /// The encoder or the frame capture failed for this turn.
  encoderFailed,

  /// The turn could not be written to the session.
  persistFailed,
}

/// A turn ended without being sent. The Student keeps talking; the session shows a plain-language message.
final class TurnRejected extends TurnOutcome {
  final TurnRejection reason;
  const TurnRejected(this.reason);
}

class TurnPipeline {
  final TurnVoiceDriver _voice;
  final Future<CapturedFrame> Function() _captureFrame;
  final int Function() _boardRevision;
  final TurnVideoEncoder Function() _createEncoder;
  final Future<TurnSpool> Function() _createSpool;
  final SessionEventWriter _writer;

  /// False when the probe or self-test said the encoder cannot work here, or it was demoted at runtime.
  final bool Function() _encoderAvailable;
  final int Function() _ceilingBytes;
  final TurnExtras Function() _extras;
  final void Function()? onEncoderFailure;
  final void Function()? onEncoderSuccess;
  final Duration frameInterval;

  final StreamController<TurnOutcome> _outcomes = StreamController.broadcast();
  StreamSubscription<TurnSignal>? _signals;
  StreamSubscription<void>? _board;
  _OpenTurn? _open;
  bool _closed = false;

  TurnPipeline({
    required TurnVoiceDriver voice,
    required Future<CapturedFrame> Function() captureFrame,
    required int Function() boardRevision,
    required Stream<void> boardChanges,
    required TurnVideoEncoder Function() createEncoder,
    required Future<TurnSpool> Function() createSpool,
    required SessionEventWriter writer,
    required bool Function() encoderAvailable,
    required int Function() ceilingBytes,
    TurnExtras Function()? extras,
    this.onEncoderFailure,
    this.onEncoderSuccess,
    this.frameInterval = const Duration(seconds: 1),
  }) : _voice = voice,
       _captureFrame = captureFrame,
       _boardRevision = boardRevision,
       _createEncoder = createEncoder,
       _createSpool = createSpool,
       _writer = writer,
       _encoderAvailable = encoderAvailable,
       _ceilingBytes = ceilingBytes,
       _extras = extras ?? (() => (uploads: const <UploadInfo>[], interruption: null)) {
    _signals = voice.signals.listen(_onSignal);
    _board = boardChanges.listen((_) => voice.boardChanged());
  }

  Stream<TurnOutcome> get outcomes => _outcomes.stream;

  void _emit(TurnOutcome outcome) {
    if (!_closed) _outcomes.add(outcome);
  }

  void _onSignal(TurnSignal signal) {
    switch (signal) {
      case TurnStarted(:final preRoll):
        final previous = _open;
        if (previous != null) unawaited(previous.abort());
        _open = _encoderAvailable() ? _OpenTurn.start(this, preRoll) : null;
      case TurnAudio(:final pcm):
        _open?.addAudio(pcm);
      case TurnDiscarded():
        final turn = _open;
        _open = null;
        if (turn != null) unawaited(turn.abort());
      case TurnFinalized(:final hasSpeech):
        final turn = _open;
        _open = null;
        unawaited(_finalize(turn, hasSpeech));
    }
  }

  Future<void> _finalize(_OpenTurn? turn, bool hasSpeech) async {
    if (turn == null) {
      _emit(const TurnRejected(TurnRejection.unsupported));
      _voice.turnDone();
      return;
    }
    final revision = _boardRevision();
    final extras = _extras();
    TurnRejection? rejection;
    try {
      final first = await turn.finish();
      if (first == null) {
        rejection = TurnRejection.encoderFailed;
        onEncoderFailure?.call();
        return;
      }
      final LadderResult result;
      try {
        result = await QualityLadder.run(
          firstResult: first,
          ceilingBytes: _ceilingBytes(),
          reencode: (tier) => _reencode(turn.spool!, tier),
        );
      } on Object {
        rejection = TurnRejection.encoderFailed;
        onEncoderFailure?.call();
        return;
      }
      onEncoderSuccess?.call();
      if (result == null) {
        rejection = TurnRejection.tooLarge;
        return;
      }
      final pending = _writer.append([
        [
          EventPayload.studentTurn(
            durationMs: turn.durationMs,
            tier: result.tier.tier,
            videoParts: 1,
            hasSpeech: hasSpeech,
            boardRevision: revision,
            uploads: extras.uploads,
            interruptionContext: extras.interruption,
          ),
          EventPayload.turnVideo(part: 0, parts: 1, video: result.bytes),
        ],
      ]);
      final List<int> seqs;
      try {
        seqs = await pending.issued;
      } on Object {
        rejection = TurnRejection.persistFailed;
        return;
      }
      _voice.sendStarted();
      _emit(
        TurnReady(
          seq: seqs.single,
          video: result.bytes,
          tier: result.tier.tier,
          durationMs: turn.durationMs,
          hasSpeech: hasSpeech,
          extras: extras,
          acked: pending.acked,
        ),
      );
    } finally {
      await turn.dispose();
      if (rejection != null) {
        _emit(TurnRejected(rejection));
        _voice.turnDone();
      }
    }
  }

  Future<Uint8List> _reencode(TurnSpool spool, EncoderTierSpec tier) async {
    final encoder = _createEncoder();
    try {
      await encoder.setup(tier);
      await for (final step in spool.read(width: tier.width, height: tier.height)) {
        await encoder.appendVideoFrame(step.rgba);
        await encoder.appendAudioFrame(step.pcm);
      }
      return await encoder.finish();
    } on Object {
      await encoder.abort();
      rethrow;
    }
  }

  /// Stops listening and drops a turn in progress.
  Future<void> dispose() async {
    _closed = true;
    await _signals?.cancel();
    await _board?.cancel();
    final turn = _open;
    _open = null;
    if (turn != null) await turn.abort();
    await _outcomes.close();
  }
}

/// One turn being captured: frames and seconds of audio are paired into encoder steps as they arrive.
///
/// Step `n` is frame `n` (captured at second `n`) with audio second `n`. A completed second is encoded once more
/// audio arrives, so the last step of the turn can use the final frame captured when the turn ends.
class _OpenTurn {
  static const int _second = TurnAudioFormat.bytesPerSecond;
  static const Duration _firstFrameWait = Duration(seconds: 5);

  final TurnVideoEncoder _encoder;
  late final FrameSampler _sampler;
  TurnSpool? spool;

  final Map<int, Uint8List> _frames = {};
  int _latestFrame = -1;
  final Completer<void> _firstFrame = Completer<void>();

  final BytesBuilder _current = BytesBuilder();
  final List<Uint8List> _waiting = []; // completed seconds not yet encoded
  int _steps = 0;
  int _audioBytes = 0;
  Future<void> _work;
  bool _failed = false;

  _OpenTurn._(this._encoder, this._work);

  factory _OpenTurn.start(TurnPipeline pipeline, Uint8List preRoll) {
    final encoder = pipeline._createEncoder();
    late final _OpenTurn turn;
    final setup = () async {
      final spool = await pipeline._createSpool();
      turn.spool = spool;
      await encoder.setup(EncoderTierSpec.t0);
    }();
    turn = _OpenTurn._(encoder, setup.catchError((Object _) {
      turn._failed = true;
    }));
    turn._sampler = FrameSampler(
      capture: pipeline._captureFrame,
      interval: pipeline.frameInterval,
      onFrame: turn._onFrame,
    )..start();
    turn.addAudio(preRoll);
    return turn;
  }

  int get durationMs => _audioBytes ~/ (_second ~/ 1000);

  void _onFrame(int index, Uint8List rgba) {
    _frames[index] = rgba;
    if (index > _latestFrame) _latestFrame = index;
    if (!_firstFrame.isCompleted) _firstFrame.complete();
  }

  void addAudio(Uint8List pcm) {
    if (pcm.isEmpty) return;
    _audioBytes += pcm.length;
    var offset = 0;
    while (offset < pcm.length) {
      // More audio arrived, so every waiting second is not the last one.
      _encodeWaiting();
      final take = (_second - _current.length).clamp(0, pcm.length - offset);
      _current.add(Uint8List.sublistView(pcm, offset, offset + take));
      offset += take;
      if (_current.length == _second) _waiting.add(_current.takeBytes());
    }
  }

  void _encodeWaiting() {
    for (final pcm in _waiting) {
      _enqueueStep(pcm, useFinalFrame: false);
    }
    _waiting.clear();
  }

  void _enqueueStep(Uint8List pcm, {required bool useFinalFrame}) {
    final index = _steps++;
    _work = _work.then((_) async {
      if (_failed) return;
      try {
        if (!_firstFrame.isCompleted) await _firstFrame.future.timeout(_firstFrameWait);
        final used = useFinalFrame ? _latestFrame : _frameIndexFor(index);
        final frame = _frames[used]!;
        // Later steps never need an older frame: drop them to bound memory.
        _frames.removeWhere((i, _) => i < used);
        await _encoder.appendVideoFrame(frame);
        await _encoder.appendAudioFrame(pcm);
        await spool!.add(frame, BoardCapture.width, BoardCapture.height, pcm);
      } on Object {
        _failed = true;
      }
    });
  }

  /// The newest frame captured at or before second [index], else the oldest one kept.
  int _frameIndexFor(int index) {
    for (var i = index; i >= 0; i--) {
      if (_frames.containsKey(i)) return i;
    }
    return _frames.keys.reduce((a, b) => a < b ? a : b);
  }

  /// Captures the final frame, encodes the remaining steps and returns the top-tier MP4, or null on failure.
  Future<Uint8List?> finish() async {
    await _sampler.finish();
    if (_current.length > 0) {
      final partial = _current.takeBytes();
      _waiting.add(Uint8List(_second)..setRange(0, partial.length, partial)); // zero-padded last second
    }
    if (_waiting.isEmpty && _steps == 0) _waiting.add(Uint8List(_second));
    for (var i = 0; i < _waiting.length; i++) {
      _enqueueStep(_waiting[i], useFinalFrame: i == _waiting.length - 1);
    }
    _waiting.clear();
    await _work;
    if (_failed) {
      await _encoder.abort();
      return null;
    }
    try {
      return await _encoder.finish();
    } on Object {
      return null;
    }
  }

  Future<void> abort() async {
    _failed = true;
    await _sampler.cancel();
    await _work;
    await _encoder.abort();
    await dispose();
  }

  Future<void> dispose() async {
    _frames.clear();
    await spool?.dispose();
  }
}
