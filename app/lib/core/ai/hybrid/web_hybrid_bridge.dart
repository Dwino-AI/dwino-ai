// ignore_for_file: prefer_initializing_formals
// The Hybrid_Bridge of the web: the Firebase JS SDK in on-device-only mode over Chrome's Prompt API (design "Hybrid
// bridge", task 23.4). Chrome desktop 139 or newer. The on-device model must be initialised inside a user gesture, so
// the model is created by an explicit `prepare` (a button in the settings, or the first Companion tool tap).
//
// The SDK modules are loaded from the Firebase CDN on first use, so nothing is added to the first download. The
// bridge makes its own Firebase app from the options of the app, so it does not depend on the version that
// `firebase_core_web` loads.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

/// The Firebase JS SDK that provides hybrid mode (12.5.0 or newer).
const String kHybridWebSdkVersion = '13.3.0';

/// The on-device input limit of the Prompt API through the SDK (design: about 9 216 tokens).
const int kHybridWebMaxInputTokens = 9216;

/// The only image types the on-device model takes on the web.
const Set<String> kHybridWebImageTypes = {'image/jpeg', 'image/png'};

class WebHybridBridge implements HybridBridge {
  /// The options of the Firebase app (`apiKey`, `appId`, `projectId`, ...). Read lazily, when the bridge is prepared.
  final Map<String, Object?> Function() _firebaseOptions;
  final StreamController<HybridStatus> _statuses = StreamController<HybridStatus>.broadcast();
  HybridStatus _status = const HybridUnsupported();
  JSObject? _model;
  bool _disposed = false;

  WebHybridBridge({required Map<String, Object?> Function() firebaseOptions}) : _firebaseOptions = firebaseOptions;

  @override
  HybridStatus get status => _status;

  @override
  Stream<HybridStatus> get statuses => _statuses.stream;

  @override
  HybridCapabilities get capabilities => _status is HybridReady
      ? const HybridCapabilities(supportsImage: true, maxInputTokens: kHybridWebMaxInputTokens, structuredOutput: true)
      : HybridCapabilities.none;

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
    if (_status is HybridReady || _preparing) return _status;
    final lm = _languageModel;
    if (lm == null) {
      _set(const HybridUnsupported());
      return _status;
    }
    try {
      final availability = (await (lm.callMethod('availability'.toJS) as JSPromise<JSString>).toDart).toDart;
      _set(switch (availability) {
        'unavailable' => const HybridUnsupported(),
        'downloading' => const HybridDownloading(),
        // `available` still needs the SDK's initialisation inside a user gesture, so it also waits for `prepare`.
        _ => const HybridDownloadable(),
      });
    } on Object {
      _set(const HybridFailed(HybridFailure('availability_failed', retryable: true)));
    }
    return _status;
  }

  bool _preparing = false;

  @override
  Future<HybridStatus> prepare() async {
    if (_status is HybridReady || _status is HybridUnsupported || _preparing) return _status;
    _preparing = true;
    try {
      _set(const HybridDownloading(0));
      final ai = await _modules();
      final model = ai.callMethod<JSObject>(
        'getGenerativeModel'.toJS,
        ai['ai'] as JSObject,
        {'mode': 'only_on_device'}.jsify(),
      );
      void onProgress(JSNumber progress) => _set(HybridDownloading(progress.toDartDouble.clamp(0.0, 1.0)));
      await (model.callMethod('initializeDeviceModel'.toJS, onProgress.toJS) as JSPromise<JSAny?>).toDart;
      _model = model;
      _set(const HybridReady());
    } on Object {
      _model = null;
      _set(const HybridFailed(HybridFailure('prepare_failed', retryable: true)));
    } finally {
      _preparing = false;
    }
    return _status;
  }

  Future<JSObject>? _loaded;

  /// The loaded SDK modules plus the `ai` service of the bridge's own Firebase app, as one object.
  Future<JSObject> _modules() => _loaded ??=
      () async {
        const base = 'https://www.gstatic.com/firebasejs/$kHybridWebSdkVersion';
        final app = await importModule('$base/firebase-app.js'.toJS).toDart;
        final aiModule = await importModule('$base/firebase-ai.js'.toJS).toDart;
        final firebaseApp = app.callMethod<JSObject>(
          'initializeApp'.toJS,
          _firebaseOptions().jsify(),
          'dwino-hybrid'.toJS,
        );
        final backend = (aiModule['GoogleAIBackend'] as JSFunction).callAsConstructor<JSObject>();
        final service = aiModule.callMethod<JSObject>('getAI'.toJS, firebaseApp, {'backend': backend}.jsify());
        // Keep the `ai` service on the module object so callers need one handle.
        aiModule['ai'] = service;
        return aiModule;
      }().catchError((Object e) {
        _loaded = null;
        throw e;
      });

  String _promptOf(HybridRequest r) {
    final schema = r.jsonSchema;
    if (schema == null) return r.prompt;
    return '${r.prompt}\n\nReply with only a JSON object that matches this JSON schema, with no other text:\n$schema';
  }

  JSArray<JSAny?> _partsOf(HybridRequest r) {
    final image = r.image;
    if (image != null && !kHybridWebImageTypes.contains(image.mimeType)) {
      throw const HybridException(HybridFailure(kHybridUnsupportedInput));
    }
    return <Object?>[
          _promptOf(r),
          if (image != null)
            {
              'inlineData': {'data': base64Encode(image.bytes), 'mimeType': image.mimeType},
            },
        ].jsify()
        as JSArray<JSAny?>;
  }

  JSObject _ready() {
    final model = _model;
    if (_status is! HybridReady || model == null) throw const HybridException(HybridFailure(kHybridNotReady));
    return model;
  }

  static HybridException _failure(Object e) =>
      e is HybridException ? e : const HybridException(HybridFailure('model_error', retryable: true));

  @override
  Future<String> generate(HybridRequest request, {HybridCancelToken? cancel}) async {
    final model = _ready();
    final parts = _partsOf(request);
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final done = Completer<String>();
    // The browser call cannot be aborted: a cancel or a timeout stops waiting and drops the answer.
    final remove = cancel?.onCancel(() {
      if (!done.isCompleted) done.completeError(const HybridException(HybridFailure(kHybridCancelled)));
    });
    final timer = Timer(request.timeout, () {
      if (!done.isCompleted) done.completeError(const HybridException(HybridFailure(kHybridTimeout)));
    });
    unawaited(
      (model.callMethod('generateContent'.toJS, parts) as JSPromise<JSObject>).toDart.then<void>(
        (result) {
          if (done.isCompleted) return;
          try {
            final response = result['response'] as JSObject;
            done.complete((response.callMethod('text'.toJS) as JSString).toDart);
          } on Object catch (e) {
            done.completeError(_failure(e));
          }
        },
        onError: (Object e) {
          if (!done.isCompleted) done.completeError(_failure(e));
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
  Stream<String> generateStream(HybridRequest request, {HybridCancelToken? cancel}) async* {
    final model = _ready();
    final parts = _partsOf(request);
    if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
    final deadline = DateTime.now().add(request.timeout);
    try {
      final result = await (model.callMethod('generateContentStream'.toJS, parts) as JSPromise<JSObject>).toDart;
      final stream = result['stream'] as JSObject;
      final symbol = (globalContext['Symbol'] as JSObject)['asyncIterator'] as JSAny;
      final iterator = stream.callMethod<JSObject>(symbol);
      final text = StringBuffer();
      while (true) {
        if (cancel?.isCancelled ?? false) throw const HybridException(HybridFailure(kHybridCancelled));
        if (DateTime.now().isAfter(deadline)) throw const HybridException(HybridFailure(kHybridTimeout));
        final next = await (iterator.callMethod('next'.toJS) as JSPromise<JSObject>).toDart;
        if ((next['done'] as JSBoolean?)?.toDart ?? false) break;
        final chunk = next['value'] as JSObject;
        text.write((chunk.callMethod('text'.toJS) as JSString).toDart);
        yield text.toString();
      }
    } on Object catch (e) {
      throw _failure(e);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _statuses.close();
  }
}
