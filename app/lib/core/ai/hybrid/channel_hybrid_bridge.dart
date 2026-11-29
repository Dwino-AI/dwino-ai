// The Hybrid_Bridge of the native platforms: a method channel and two event channels to a thin native handler that
// only exposes the Firebase AI Logic hybrid calls (design "Hybrid bridge", A5). Android: the Kotlin handler in the
// app; iOS and macOS: the `firebase_ai_hybrid_apple` plugin. Both pass the SDK values through and [HybridCodec]
// reads either form. Every decision is made here.
//
// Native protocol:
// - every call that builds an SDK object also carries `backend` (`google_ai` | `agent_platform`) and `location`
// - method `checkStatus` -> `{status}` (the SDK status name)
// - method `warmUp` -> null
// - method `generate` {id, prompt, mode, cloudModel?, maxOutputTokens?, timeoutMs, imageBytes?, imageMime?}
//   -> `{text, inferenceSource | modelVersion, usage?}` or `{error, retryable?}`
// - method `cancel` {id}
// - event channel `download`: raw download events, see [HybridCodec.downloadEvent]
// - event channel `stream` (arguments as `generate`): `{text}` pieces or `{snapshot}` texts so far, then
//   `{done, inferenceSource | modelVersion, usage?}`
import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:flutter/services.dart';

const String kHybridMethodChannel = 'dev.berete.dwinoai/hybrid';
const String kHybridDownloadChannel = 'dev.berete.dwinoai/hybrid/download';
const String kHybridStreamChannel = 'dev.berete.dwinoai/hybrid/stream';

/// What the Android on-device model (ML Kit Prompt API) takes. Verify the token limit on a device (Open Item 2).
const HybridCapabilities kAndroidHybridCapabilities = HybridCapabilities(supportsImage: true, maxInputTokens: 4000);

/// What Apple's system model takes through the SDK: text only, about 4 096 tokens.
const HybridCapabilities kAppleHybridCapabilities = HybridCapabilities(supportsImage: false, maxInputTokens: 4096);

class ChannelHybridBridge implements HybridBridge {
  final MethodChannel _method;
  final EventChannel _downloadEvents;
  final EventChannel _streamEvents;
  final HybridCapabilities _platformCapabilities;

  /// The Firebase AI Logic backend (`google_ai` or `agent_platform`) and the Agent Platform location, sent with every call that
  /// builds an SDK object. Native handlers only pick the SDK backend from them.
  final String backend;
  final String location;

  /// Time added to a request's own timeout before Dart gives up on a native side that never answered.
  final Duration grace;
  final StreamController<HybridStatus> _statuses = StreamController<HybridStatus>.broadcast();
  HybridStatus _status = const HybridUnknown();
  Future<HybridStatus>? _preparing;
  int _next = 0;
  bool _disposed = false;

  ChannelHybridBridge({
    MethodChannel? method,
    EventChannel? downloadEvents,
    EventChannel? streamEvents,
    HybridCapabilities capabilities = kAndroidHybridCapabilities,
    this.backend = 'google_ai',
    this.location = '',
    this.grace = const Duration(seconds: 5),
  }) : _method = method ?? const MethodChannel(kHybridMethodChannel),
       _downloadEvents = downloadEvents ?? const EventChannel(kHybridDownloadChannel),
       _streamEvents = streamEvents ?? const EventChannel(kHybridStreamChannel),
       _platformCapabilities = capabilities;

  @override
  bool get available => true;

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _statuses.stream;

  @override
  HybridCapabilities get capabilities =>
      _status is HybridUnsupported || _status is HybridUnknown ? HybridCapabilities.none : _platformCapabilities;

  void _set(HybridStatus next) {
    if (_disposed || next == _status) return;
    _status = next;
    _statuses.add(next);
  }

  static HybridFailure _failureOf(Object e) => switch (e) {
    PlatformException(:final code) => HybridFailure(code),
    _ => const HybridFailure(kHybridBadMessage),
  };

  Map<String, Object?> get _backendArgs => {'backend': backend, 'location': location};

  void _cancelNative(String id) =>
      unawaited(_method.invokeMethod<void>('cancel', {'id': id}).catchError((Object _) {}));

  @override
  Future<HybridStatus> refresh() async {
    if (_disposed || _preparing != null) return _status;
    return _readStatus();
  }

  Future<HybridStatus> _readStatus() async {
    try {
      _set(HybridCodec.status(await _method.invokeMethod<Object?>('checkStatus', _backendArgs)));
    } on MissingPluginException {
      _set(const HybridUnsupported(kHybridNoSdk));
    } on PlatformException catch (e) {
      _set(HybridFailed(_failureOf(e)));
    }
    return _status;
  }

  @override
  Future<HybridStatus> prepare() => _preparing ??= _prepare().whenComplete(() => _preparing = null);

  Future<HybridStatus> _prepare() async {
    if (_disposed) return _status;
    await _readStatus();
    if (_status is HybridDownloadable || _status is HybridDownloading || _status is HybridFailed) {
      final done = Completer<void>();
      int? total;
      _set(const HybridDownloading(0));
      final sub = _downloadEvents.receiveBroadcastStream(_backendArgs).listen(
        (event) {
          if (event is Map && event['event'] == 'started' && event['bytesToDownload'] is int) {
            total = event['bytesToDownload'] as int;
          }
          final next = HybridCodec.downloadEvent(event, total: total);
          if (next == null) return;
          if (next is HybridReady || next is HybridFailed) {
            if (next is HybridFailed) _set(next);
            if (!done.isCompleted) done.complete();
          } else {
            _set(next);
          }
        },
        onError: (Object e) {
          _set(HybridFailed(_failureOf(e)));
          if (!done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
      );
      await done.future;
      await sub.cancel();
      if (_status is HybridFailed) return _status;
    }
    // Loaded into memory, the first call answers without the start-up delay.
    try {
      await _method.invokeMethod<void>('warmUp', _backendArgs);
    } on Object {
      // A failed warm-up changes nothing: the first call loads the model itself.
    }
    return _readStatus();
  }

  String _id() => 'h${_next++}';

  @override
  Future<HybridResponse> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final id = _id();
    final done = Completer<HybridResponse>();

    void stop(String code) {
      _cancelNative(id);
      if (!done.isCompleted) done.completeError(HybridException(HybridFailure(code)));
    }

    final remove = cancel?.onCancel(() => stop(kHybridCancelled));
    final timer = Timer(request.timeout + grace, () => stop(kHybridTimeout));
    unawaited(
      _method
          .invokeMethod<Object?>('generate', {...HybridCodec.request(request, id: id), ..._backendArgs})
          .then<void>(
            (reply) {
              if (done.isCompleted) return;
              try {
                done.complete(HybridCodec.response(reply));
              } on HybridException catch (e) {
                done.completeError(e);
              }
            },
            onError: (Object e, StackTrace s) {
              if (done.isCompleted) return;
              done.completeError(
                e is MissingPluginException
                    ? HybridException(const HybridFailure(kHybridNotReady), cause: e, causeStack: s)
                    : HybridException(_failureOf(e), cause: e, causeStack: s),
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
  Stream<HybridChunk> generateStream(HybridRequest request, {HybridCancelToken? cancel}) {
    late StreamController<HybridChunk> out;
    StreamSubscription<Object?>? sub;
    Timer? timer;
    void Function()? remove;
    final id = _id();
    var soFar = '';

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

    out = StreamController<HybridChunk>(
      onListen: () {
        if (cancel?.isCancelled ?? false) return finish(const HybridException(HybridFailure(kHybridCancelled)));
        remove = cancel?.onCancel(() => abort(kHybridCancelled));
        timer = Timer(request.timeout + grace, () => abort(kHybridTimeout));
        sub = _streamEvents
            .receiveBroadcastStream({...HybridCodec.request(request, id: id), ..._backendArgs})
            .listen(
              (message) {
                try {
                  final chunk = HybridCodec.chunk(message, soFar);
                  soFar = chunk.text;
                  if (!out.isClosed) out.add(chunk);
                  if (chunk.done != null) finish();
                } on HybridException catch (e) {
                  finish(e);
                }
              },
              onError: (Object e, StackTrace s) => finish(HybridException(_failureOf(e), cause: e, causeStack: s)),
              onDone: () => finish(const HybridException(HybridFailure(kHybridBadMessage))),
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
    await _statuses.close();
  }
}
