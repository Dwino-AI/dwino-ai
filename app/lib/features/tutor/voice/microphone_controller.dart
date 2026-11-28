// Owns the microphone: it exists only while the session screen is open, the app is in the foreground and the
// Student has not muted (Requirements 22.9, 22.11, 22.12). Pure Dart over [AudioCapture].
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/features/tutor/voice/audio_capture.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_error.dart';

enum MicState {
  /// The session screen is not open.
  closed,

  /// Open but not recording: the Student muted, or the app is in the background.
  idle,

  /// Asking for the permission (the browser prompt may be on screen) or opening the recorder.
  starting,
  listening,

  /// Permission was refused: draw-only mode, with a hint and a way to ask again (Requirement 22.11).
  permissionDenied,

  /// The recorder failed to start or stopped with an error; see [MicrophoneController.failure].
  failed,
}

class MicrophoneController {
  final AudioCapture _capture;
  MicrophoneController(this._capture);

  final StreamController<Uint8List> _audio = StreamController.broadcast();
  final StreamController<MicState> _states = StreamController.broadcast();

  StreamSubscription<Uint8List>? _subscription;
  MicState _state = MicState.closed;
  MicrophoneError? _failure;
  bool _open = false;
  bool _muted = false;
  bool _foreground = true;
  Future<void> _queue = Future.value();

  /// PCM16 little-endian chunks while listening.
  Stream<Uint8List> get audio => _audio.stream;
  Stream<MicState> get states => _states.stream;
  MicState get state => _state;
  bool get muted => _muted;

  /// Why the state is [MicState.failed], for the message. Null in every other state.
  MicrophoneError? get failure => _failure;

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
    // During a start the change is applied when the start ends (see `_apply`).
    if (_starting) return Future.value();
    return _reconcile();
  }

  /// Asks for the permission again after a refusal, for the hint action.
  Future<void> retryPermission() {
    if (_state == MicState.permissionDenied || _state == MicState.failed) _setState(MicState.idle);
    return _reconcile();
  }

  /// The permission request or the recorder start is running. The permission prompt itself takes the focus (the
  /// browser prompt blurs the page; the iOS and Android prompts make the app `inactive`), so a focus loss then is not
  /// the Student leaving: it must not cancel the start and show "Voice off" in the middle of it.
  bool _starting = false;

  bool get _wanted => _open && !_muted && (_foreground || _starting);

  /// Changes are applied one after the other, so a quick mute and unmute never leaves two recorders.
  Future<void> _reconcile() => _queue = _queue.then((_) => _apply()).catchError((Object _) {});

  Future<void> _apply() async {
    if (!_wanted) {
      await _release();
      _setState(_open ? MicState.idle : MicState.closed);
      return;
    }
    if (_subscription != null) return;
    // Permission prompts and recorder start-up can take seconds: say so instead of showing the previous state.
    _setState(MicState.starting);
    _starting = true;
    try {
      final permission = await _capture.ensurePermission();
      if (permission == MicPermission.denied) {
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
        onError: (Object error) => unawaited(_fail(error)),
        onDone: () => unawaited(_release()),
      );
      _setState(MicState.listening);
      if (!_foreground) {
        // The focus left during the start. It usually comes back as the prompt closes; if it has not after a short
        // grace, the app really is in the background and the microphone is released.
        unawaited(Future<void>.delayed(_focusGrace, () => _foreground ? null : _reconcile()));
      }
    } catch (error) {
      await _fail(error);
    } finally {
      _starting = false;
    }
  }

  static const Duration _focusGrace = Duration(milliseconds: 800);

  /// A refused permission keeps the draw-only mode; every other error is a failure with a message of its own.
  Future<void> _fail(Object error) async {
    await _release();
    AppLog.error(LogCode.microphoneFailed, error: error);
    final mapped = mapMicrophoneError(error);
    if (mapped == MicrophoneError.permissionDenied) {
      _setState(MicState.permissionDenied);
      return;
    }
    _failure = mapped;
    _setState(MicState.failed);
  }

  Future<void> _release() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    if (subscription != null) await _capture.stop();
  }

  void _setState(MicState next) {
    if (next != MicState.failed) _failure = null;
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
