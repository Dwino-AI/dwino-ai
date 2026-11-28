import 'dart:async';

/// A resource created on first use and released a fixed time after the last user let go (Requirement 40.8: VAD and
/// Turn_Detector sessions 60 s after the last session screen closes).
class IdleResource<T> {
  final Future<T> Function() create;
  final Future<void> Function(T value) dispose;
  final Duration idle;

  IdleResource({required this.create, required this.dispose, this.idle = const Duration(seconds: 60)});

  Future<T>? _value;
  int _users = 0;
  Timer? _timer;

  bool get loaded => _value != null;

  /// Creates an instance nobody else holds, for a check that must not share one with live use. Pair with
  /// [adoptOrDispose].
  Future<T> createDetached() => create();

  /// Ends the use of a detached [value]: it becomes the shared instance when there is none yet (so the next
  /// [acquire] finds it warm, released after [idle] like any other), otherwise it is disposed.
  Future<void> adoptOrDispose(T value) async {
    if (_value == null) {
      _value = Future.value(value);
      if (_users == 0) {
        _timer?.cancel();
        _timer = Timer(idle, () => unawaited(_free()));
      }
      return;
    }
    await dispose(value);
  }

  /// Takes a reference and returns the resource, creating it when needed. Pair with [release].
  Future<T> acquire() {
    _users++;
    _timer?.cancel();
    _timer = null;
    final pending = _value ??= create().catchError((Object e) {
      _value = null; // A failed creation is tried again by the next acquire.
      throw e;
    });
    return pending;
  }

  void release() {
    if (_users > 0) _users--;
    if (_users == 0 && _value != null) {
      _timer?.cancel();
      _timer = Timer(idle, () => unawaited(_free()));
    }
  }

  Future<void> _free() async {
    if (_users > 0) return;
    final pending = _value;
    _value = null;
    _timer = null;
    if (pending != null) {
      try {
        await dispose(await pending);
      } catch (_) {}
    }
  }

  /// Releases now, regardless of users (sign-out, app shutdown).
  Future<void> disposeNow() async {
    _users = 0;
    _timer?.cancel();
    await _free();
  }
}
