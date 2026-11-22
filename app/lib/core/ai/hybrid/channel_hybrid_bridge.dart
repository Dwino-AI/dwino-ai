// The Hybrid_Bridge of Android, iOS and macOS: one method channel and two event channels to the native handlers
// (design "Hybrid bridge"). The protocol is the same on every platform; the native side runs the platform SDK in
// on-device-only mode and never logs a prompt.
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:flutter/services.dart';

const String kHybridMethodChannel = 'dev.berete.dwinoai/hybrid';
const String kHybridStatusChannel = 'dev.berete.dwinoai/hybrid/status';
const String kHybridStreamChannel = 'dev.berete.dwinoai/hybrid/stream';

class ChannelHybridBridge implements HybridBridge {
  final MethodChannel _method;
  final EventChannel _statusEvents;
  final EventChannel _streamEvents;

  /// Time added to a request's own timeout before Dart gives up on a native side that never answered.
  final Duration grace;
  final StreamController<HybridStatus> _statuses = StreamController<HybridStatus>.broadcast();
  StreamSubscription<Object?>? _statusSub;
  HybridStatus _status = const HybridUnsupported();
  HybridCapabilities _capabilities = HybridCapabilities.none;
  int _next = 0;
  bool _disposed = false;

  ChannelHybridBridge({
    MethodChannel? method,
    EventChannel? statusEvents,
    EventChannel? streamEvents,
    this.grace = const Duration(seconds: 5),
  }) : _method = method ?? const MethodChannel(kHybridMethodChannel),
       _statusEvents = statusEvents ?? const EventChannel(kHybridStatusChannel),
       _streamEvents = streamEvents ?? const EventChannel(kHybridStreamChannel);

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _statuses.stream;

  @override
  HybridCapabilities get capabilities => _capabilities;

  void _set(HybridStatus next) {
    if (_disposed || next == _status) return;
    _status = next;
    _statuses.add(next);
  }

  void _listenToStatus() {
    _statusSub ??= _statusEvents.receiveBroadcastStream().listen(
      (message) => _set(HybridCodec.status(message)),
      onError: (Object e) => _set(HybridFailed(_failureOf(e))),
    );
  }

  static HybridFailure _failureOf(Object e) => switch (e) {
    PlatformException(:final code) => HybridFailure(code),
    _ => const HybridFailure(kHybridBadMessage),
  };

  Future<T?> _invoke<T>(String method, [Object? args]) async {
    try {
      return await _method.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw const _NoNativeSide();
    }
  }

  void _cancelNative(String id) =>
      unawaited(_method.invokeMethod<void>('cancel', {'id': id}).catchError((Object _) {}));

  @override
  Future<HybridStatus> refresh() async {
    if (_disposed) return _status;
    try {
      _listenToStatus();
      _set(HybridCodec.status(await _invoke<Object?>('status')));
      if (_status is HybridUnsupported) {
        _capabilities = HybridCapabilities.none;
      } else {
        _capabilities = HybridCodec.capabilities(await _invoke<Object?>('capabilities'));
      }
    } on _NoNativeSide {
      _set(const HybridUnsupported());
    } on PlatformException catch (e) {
      _set(HybridFailed(_failureOf(e)));
    }
    return _status;
  }

  @override
  Future<HybridStatus> prepare() async {
    if (_disposed) return _status;
    if (_status is HybridUnsupported || _status is HybridReady) return _status;
    try {
      _listenToStatus();
      _set(const HybridDownloading());
      _set(HybridCodec.status(await _invoke<Object?>('prepare')));
      if (_status is HybridReady) _capabilities = HybridCodec.capabilities(await _invoke<Object?>('capabilities'));
    } on _NoNativeSide {
      _set(const HybridUnsupported());
    } on PlatformException catch (e) {
      _set(HybridFailed(_failureOf(e)));
    }
    return _status;
  }

  void _check(HybridRequest r) {
    if (_status is! HybridReady) throw const HybridException(HybridFailure(kHybridNotReady));
    if (r.image != null && !_capabilities.supportsImage) {
      throw const HybridException(HybridFailure(kHybridUnsupportedInput));
    }
    if (r.jsonSchema != null && !_capabilities.structuredOutput) {
      throw const HybridException(HybridFailure(kHybridUnsupportedInput));
    }
  }

  String _id() => 'h${_next++}';

  @override
  Future<String> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    _check(request);
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final id = _id();
    final done = Completer<String>();

    void stop(String code) {
      _cancelNative(id);
      if (!done.isCompleted) done.completeError(HybridException(HybridFailure(code)));
    }

    final remove = cancel?.onCancel(() => stop(kHybridCancelled));
    final timer = Timer(request.timeout + grace, () => stop(kHybridTimeout));
    unawaited(
      _invoke<Object?>('generate', HybridCodec.request(request, id: id)).then<void>(
        (reply) {
          if (done.isCompleted) return;
          try {
            done.complete(HybridCodec.text(reply));
          } on HybridException catch (e) {
            done.completeError(e);
          }
        },
        onError: (Object e) {
          if (done.isCompleted) return;
          done.completeError(
            e is _NoNativeSide ? const HybridException(HybridFailure(kHybridNotReady)) : HybridException(_failureOf(e)),
          );
        },
      ),
    );
    try {
      return await done.future;
    } finally {
      timer.cancel();
      remove?.call();
    }
  }

  @override
  Stream<String> generateStream(HybridRequest request, {HybridCancelToken? cancel}) {
    late StreamController<String> out;
    StreamSubscription<Object?>? sub;
    Timer? timer;
    VoidCallback? remove;
    final id = _id();

    void finish([HybridException? error]) {
      timer?.cancel();
      remove?.call();
      final s = sub;
      sub = null;
      if (s != null) unawaited(s.cancel());
      if (out.isClosed) return;
      if (error != null) out.addError(error);
      unawaited(out.close());
    }

    void abort(String code) {
      _cancelNative(id);
      finish(HybridException(HybridFailure(code)));
    }

    out = StreamController<String>(
      onListen: () {
        try {
          _check(request);
        } on HybridException catch (e) {
          finish(e);
          return;
        }
        if (cancel?.isCancelled ?? false) return finish(const HybridException(HybridFailure(kHybridCancelled)));
        remove = cancel?.onCancel(() => abort(kHybridCancelled));
        timer = Timer(request.timeout + grace, () => abort(kHybridTimeout));
        sub = _streamEvents
            .receiveBroadcastStream(HybridCodec.request(request, id: id))
            .listen(
              (message) {
                try {
                  final text = HybridCodec.streamEvent(message);
                  if (text == null) return finish();
                  if (!out.isClosed) out.add(text);
                } on HybridException catch (e) {
                  finish(e);
                }
              },
              onError: (Object e) => finish(HybridException(_failureOf(e))),
              onDone: finish,
            );
      },
      onCancel: () {
        timer?.cancel();
        remove?.call();
        final s = sub;
        sub = null;
        if (s == null) return null;
        _cancelNative(id);
        return s.cancel();
      },
    );
    return out.stream;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _statusSub?.cancel();
    await _statuses.close();
  }
}

class _NoNativeSide implements Exception {
  const _NoNativeSide();
}
