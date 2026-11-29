// ignore_for_file: prefer_initializing_formals
// The Hybrid_Bridge of the web: the Firebase JS SDK hybrid mode over Chrome's Prompt API (design "Hybrid bridge",
// A5). It uses the default Firebase app that FlutterFire already initialised (with its App Check), so Firebase is set
// up once: `firebase_core_web` keeps the loaded `firebase-app.js` module on `window.firebase_core`, and the AI module
// is loaded from the same CDN folder and version on first use, so both share the same app registry. Nothing is added
// to the first download.
//
// This file only calls the SDK and the browser and passes their values on; every decision is made in Dart.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

/// What Chrome's on-device model takes through the SDK: text and one JPEG or PNG image, about 9 216 tokens.
const HybridCapabilities kWebHybridCapabilities = HybridCapabilities(supportsImage: true, maxInputTokens: 9216);

class WebHybridBridge implements HybridBridge {
  /// The Firebase JS SDK version FlutterFire loaded. The AI module must be the same version to share its app.
  final String Function() _sdkVersion;
  final StreamController<HybridStatus> _statuses = StreamController<HybridStatus>.broadcast();
  HybridStatus _status = const HybridUnknown();
  Future<HybridStatus>? _preparing;
  bool _disposed = false;

  /// The Firebase AI Logic backend (`google_ai` | `agent_platform`) and the Agent Platform location.
  final String _backend;
  final String _location;

  WebHybridBridge({required String Function() sdkVersion, String backend = 'google_ai', String location = ''})
    : _sdkVersion = sdkVersion,
      _backend = backend,
      _location = location;

  @override
  bool get available => true;

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _statuses.stream;

  @override
  HybridCapabilities get capabilities =>
      _status is HybridUnsupported || _status is HybridUnknown ? HybridCapabilities.none : kWebHybridCapabilities;

  void _set(HybridStatus next) {
    if (_disposed || next == _status) return;
    _status = next;
    _statuses.add(next);
  }

  /// Chrome's `LanguageModel` global, or null in browsers without the Prompt API.
  JSObject? get _languageModel {
    final value = globalContext['LanguageModel'];
    return value.isA<JSObject>() ? value as JSObject : null;
  }

  @override
  Future<HybridStatus> refresh() async {
    if (_disposed || _preparing != null) return _status;
    return _readStatus();
  }

  Future<HybridStatus> _readStatus() async {
    final lm = _languageModel;
    if (lm == null) {
      _set(const HybridUnsupported(kHybridNoPromptApi));
      return _status;
    }
    try {
      // The same options the Firebase JS SDK passes to `LanguageModel.create` (text input and output in English).
      final options = <String, Object?>{
        'expectedInputs': [
          {
            'type': 'text',
            'languages': ['en'],
          },
        ],
        'expectedOutputs': [
          {
            'type': 'text',
            'languages': ['en'],
          },
        ],
      }.jsify();
      final value = (await (lm.callMethod('availability'.toJS, options) as JSPromise<JSString>).toDart).toDart;
      _set(HybridCodec.status({'status': value}));
    } on Object {
      _set(const HybridFailed(HybridFailure('availability_failed', retryable: true)));
    }
    return _status;
  }

  @override
  Future<HybridStatus> prepare() => _preparing ??= _prepare().whenComplete(() => _preparing = null);

  /// Initialises the on-device model of the SDK. Must start inside a user gesture (Chrome's rule).
  Future<HybridStatus> _prepare() async {
    if (_disposed) return _status;
    await _readStatus();
    if (_status is HybridUnsupported || _status is HybridReady) return _status;
    try {
      _set(const HybridDownloading(0));
      final model = await _model(const HybridRequest(prompt: '', mode: HybridMode.onlyOnDevice));
      void onProgress(JSNumber fraction) {
        final next = HybridCodec.downloadEvent({'event': 'progress', 'fraction': fraction.toDartDouble});
        if (next != null) _set(next);
      }

      await (model.callMethod('initializeDeviceModel'.toJS, onProgress.toJS) as JSPromise<JSAny?>).toDart;
    } on Object {
      _set(const HybridFailed(HybridFailure('download_failed', retryable: true)));
      return _status;
    }
    return _readStatus();
  }

  Future<JSObject>? _loaded;

  /// The `firebase-ai.js` module and the AI service of the default app.
  Future<({JSObject module, JSObject ai})> _ai() async {
    final module = await (_loaded ??=
        importModule('https://www.gstatic.com/firebasejs/${_sdkVersion()}/firebase-ai.js'.toJS).toDart
            .catchError((Object e) {
              _loaded = null;
              throw e;
            }));
    final core = globalContext['firebase_core'];
    if (!core.isA<JSObject>()) throw const HybridException(HybridFailure(kHybridNotReady));
    final app = (core as JSObject).callMethod<JSObject>('getApp'.toJS);
    final backend = _backend == 'agent_platform'
        ? (module['AgentPlatformBackend'] as JSFunction).callAsConstructor<JSObject>(_location.toJS)
        : (module['GoogleAIBackend'] as JSFunction).callAsConstructor<JSObject>();
    final ai = module.callMethod<JSObject>(
      'getAI'.toJS,
      app,
      <String, Object?>{'useLimitedUseAppCheckTokens': true}.jsify() as JSObject..['backend'] = backend,
    );
    return (module: module, ai: ai);
  }

  /// A model for one request: the mode and the cloud model come from Dart.
  Future<JSObject> _model(HybridRequest r) async {
    final (:module, :ai) = await _ai();
    final params = <String, Object?>{
      'mode': r.mode.wire,
      if (r.cloudModel != null)
        'inCloudParams': {
          'model': r.cloudModel,
          if (r.maxOutputTokens != null && r.maxOutputTokens! > 0)
            'generationConfig': {'maxOutputTokens': r.maxOutputTokens},
        },
    };
    return module.callMethod<JSObject>('getGenerativeModel'.toJS, ai, params.jsify());
  }

  JSArray<JSAny?> _parts(HybridRequest r) =>
      <Object?>[
            r.prompt,
            if (r.image != null)
              {
                'inlineData': {'data': base64Encode(r.image!.bytes), 'mimeType': r.image!.mimeType},
              },
          ].jsify()
          as JSArray<JSAny?>;

  /// The SDK response as the plain map the codec reads.
  static Map<String, Object?> _map(JSObject response) => {
    'text': (response.callMethod('text'.toJS) as JSString).toDart,
    'inferenceSource': (response['inferenceSource'] as JSString?)?.toDart,
    'usage': response['usageMetadata']?.dartify(),
  };

  static HybridException _failure(Object e, [StackTrace? s]) => e is HybridException
      ? e
      : HybridException(const HybridFailure('model_error', retryable: true), cause: e, causeStack: s);

  @override
  Future<HybridResponse> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final done = Completer<HybridResponse>();
    // A browser call cannot be aborted: a cancel or a timeout stops waiting and drops the answer.
    final remove = cancel?.onCancel(() {
      if (!done.isCompleted) done.completeError(const HybridException(HybridFailure(kHybridCancelled)));
    });
    final timer = Timer(request.timeout, () {
      if (!done.isCompleted) done.completeError(const HybridException(HybridFailure(kHybridTimeout)));
    });
    unawaited(() async {
      try {
        final model = await _model(request);
        final result = await (model.callMethod('generateContent'.toJS, _parts(request)) as JSPromise<JSObject>).toDart;
        final response = HybridCodec.response(_map(result['response'] as JSObject));
        if (!done.isCompleted) done.complete(response);
      } on Object catch (e, s) {
        if (!done.isCompleted) done.completeError(_failure(e, s));
      }
    }());
    try {
      return await done.future;
    } finally {
      timer.cancel();
      remove?.call();
    }
  }

  @override
  Stream<HybridChunk> generateStream(HybridRequest request, {HybridCancelToken? cancel}) async* {
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final deadline = DateTime.now().add(request.timeout);
    try {
      final model = await _model(request);
      final result =
          await (model.callMethod('generateContentStream'.toJS, _parts(request)) as JSPromise<JSObject>).toDart;
      final stream = result['stream'] as JSObject;
      final symbol = (globalContext['Symbol'] as JSObject)['asyncIterator'] as JSAny;
      final iterator = stream.callMethod<JSObject>(symbol);
      var soFar = '';
      while (true) {
        if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
        if (DateTime.now().isAfter(deadline)) throw const HybridException(HybridFailure(kHybridTimeout));
        final next = await (iterator.callMethod('next'.toJS) as JSPromise<JSObject>).toDart;
        if ((next['done'] as JSBoolean?)?.toDart ?? false) break;
        final piece = ((next['value'] as JSObject).callMethod('text'.toJS) as JSString).toDart;
        final chunk = HybridCodec.chunk({'text': piece}, soFar);
        soFar = chunk.text;
        yield chunk;
      }
      final last = await (result['response'] as JSPromise<JSObject>).toDart;
      final map = _map(last);
      yield HybridCodec.chunk({'done': true, 'inferenceSource': map['inferenceSource'], 'usage': map['usage']}, soFar);
    } on Object catch (e, s) {
      throw _failure(e, s);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _statuses.close();
  }
}
