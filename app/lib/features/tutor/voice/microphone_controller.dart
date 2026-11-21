// Owns the microphone: it exists only while the session screen is open, the app is in the foreground and the
// Student has not muted (Requirements 22.9, 22.11, 22.12). Pure Dart over [AudioCapture].
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/audio_capture.dart';

enum MicState {
  /// The session screen is not open.
  closed,

  /// Open but not recording: the Student muted, or the app is in the background.
  idle,
  listening,

  /// Permission was refused: draw-only mode, with a hint and a way to ask again (Requirement 22.11).
  permissionDenied,

  /// The recorder failed to start.
  failed,
}

class MicrophoneController {
  final AudioCapture _capture;
  MicrophoneController(this._capture);

  final StreamController<Uint8List> _audio = StreamController.broadcast();
  final StreamController<MicState> _states = StreamController.broadcast();

  StreamSubscription<Uint8List>? _subscription;
  MicState _state = MicState.closed;
  bool _open = false;
  bool _muted = false;
  bool _foreground = true;
  Future<void> _queue = Future.value();

  /// PCM16 little-endian chunks while listening.
  Stream<Uint8List> get audio => _audio.stream;
  Stream<MicState> get states => _states.stream;
  MicState get state => _state;
  bool get muted => _muted;

  /// The screen opened. Starts listening unless [muted].
  Future<void> open({bool muted = false}) {
    _open = true;
    _muted = muted;
    return _reconcile();
  }

  /// The screen closed: releases the microphone.
  Future<void> close() {
    _open = false;
    return _reconcile();
  }

  Future<void> setMuted(bool muted) {
    _muted = muted;
    return _reconcile();
  }

  /// Lifecycle `paused` or `inactive` releases the microphone; `resumed` takes it back (Requirement 22.12).
  Future<void> setForeground(bool foreground) {
    _foreground = foreground;
    return _reconcile();
  }

  /// Asks for the permission again after a refusal, for the hint action.
  Future<void> retryPermission() {
    if (_state == MicState.permissionDenied || _state == MicState.failed) _setState(MicState.idle);
    return _reconcile();
  }

  bool get _wanted => _open && !_muted && _foreground;

  /// Changes are applied one after the other, so a quick mute and unmute never leaves two recorders.
  Future<void> _reconcile() => _queue = _queue.then((_) => _apply()).catchError((Object _) {});

  Future<void> _apply() async {
    if (!_wanted) {
      await _release();
      _setState(_open ? MicState.idle : MicState.closed);
      return;
    }
    if (_subscription != null) return;
    try {
      if (await _capture.ensurePermission() == MicPermission.denied) {
        _setState(MicState.permissionDenied);
        return;
      }
      final stream = await _capture.start();
      if (!_wanted) {
        // Muted or closed while the recorder was starting.
        await _capture.stop();
        _setState(_open ? MicState.idle : MicState.closed);
        return;
      }
      _subscription = stream.listen(
        (chunk) {
          if (!_audio.isClosed) _audio.add(chunk);
        },
        onError: (Object _) => unawaited(_fail()),
        onDone: () => unawaited(_release()),
      );
      _setState(MicState.listening);
    } catch (_) {
      await _release();
      _setState(MicState.failed);
    }
  }

  Future<void> _fail() async {
    await _release();
    _setState(MicState.failed);
  }

  Future<void> _release() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    if (subscription != null) await _capture.stop();
  }

  void _setState(MicState next) {
    if (_state == next) return;
    _state = next;
    if (!_states.isClosed) _states.add(next);
  }

  Future<void> dispose() async {
    _open = false;
    await _reconcile();
    await _audio.close();
    await _states.close();
  }
}
