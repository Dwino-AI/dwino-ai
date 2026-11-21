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
