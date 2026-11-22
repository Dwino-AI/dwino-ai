// ignore_for_file: prefer_initializing_formals
// Samples the board at 1 frame per second while a Student_Turn is open (Requirement 22.2, 23).
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/board_capture.dart';

/// Captures one frame when started, one more every [interval], and a final one on [finish]. Frames are delivered
/// in order, one capture at a time: a slow capture delays the next frame instead of running beside it, so frame
/// `n` always lines up with second `n` of the audio.
class FrameSampler {
  final Future<CapturedFrame> Function() _capture;
  final Duration interval;
  final void Function(int index, Uint8List rgba) _onFrame;
  final void Function(Object error)? onError;

  Timer? _timer;
  Future<void> _chain = Future.value();
  int _next = 0;
  bool _running = false;

  FrameSampler({
    required Future<CapturedFrame> Function() capture,
    required void Function(int index, Uint8List rgba) onFrame,
    this.interval = const Duration(seconds: 1),
    this.onError,
  }) : _capture = capture,
       _onFrame = onFrame;

  /// Frames delivered or queued so far.
  int get frameCount => _next;

  bool get isRunning => _running;

  void start() {
    if (_running) return;
    _running = true;
    _enqueue();
    _timer = Timer.periodic(interval, (_) => _enqueue());
  }

  /// Stops the timer and captures the last frame. Completes after every queued frame was delivered.
  Future<void> finish() async {
    if (!_running) return;
    _timer?.cancel();
    _timer = null;
    _running = false;
    _enqueue();
    await _chain;
  }

  /// Stops without a final frame (the turn was discarded).
  Future<void> cancel() async {
    _timer?.cancel();
    _timer = null;
    _running = false;
    await _chain;
  }

  void _enqueue() {
    final index = _next++;
    _chain = _chain.then((_) async {
      try {
        final frame = await _capture();
        _onFrame(index, frame.rgba);
      } on Object catch (e) {
        onError?.call(e);
      }
    });
  }
}
