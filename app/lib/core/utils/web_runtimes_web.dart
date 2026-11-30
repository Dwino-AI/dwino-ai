import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:mediapipe_audio/mediapipe_audio.dart' show MediaPipeWebRuntime;
import 'package:web/web.dart' as web;

/// True when the dart define asks for the runtimes served from `web/` instead of the CDNs.
const bool kLocalWebRuntimes = bool.fromEnvironment('LOCAL_WEB_RUNTIMES');

const String _onnxCdnUrl = 'https://cdn.jsdelivr.net/npm/onnxruntime-web@1.30.0/dist/ort.min.js';
const String _onnxLocalUrl = 'onnxruntime/ort.min.js';

/// Points MediaPipe at the local copy when [kLocalWebRuntimes] is set. Otherwise its default CDN stays. Call before the
/// first MediaPipe task is created.
void configureWebRuntimes() {
  if (kLocalWebRuntimes) MediaPipeWebRuntime.baseUrl = 'mediapipe/';
}

Future<void>? _onnxLoading;

/// Loads onnxruntime-web (the `ort` global that `flutter_onnxruntime` needs) once, from the CDN or the local copy.
/// A failed load is not kept, so the next call tries again.
Future<void> ensureOnnxRuntimeLoaded() {
  if (globalContext.has('ort')) return Future.value();
  final loading = _onnxLoading ??= _inject().catchError((Object e) {
    _onnxLoading = null;
    throw e;
  });
  return loading;
}

Future<void> _inject() {
  final done = Completer<void>();
  final script = web.HTMLScriptElement()
    ..src = Uri.parse(web.document.baseURI).resolve(kLocalWebRuntimes ? _onnxLocalUrl : _onnxCdnUrl).toString()
    ..async = true;
  script.onload = ((web.Event _) => done.complete()).toJS;
  script.onerror = ((web.Event _) {
    script.remove();
    done.completeError(StateError('onnxruntime-web failed to load from ${script.src}'));
  }).toJS;
  web.document.head!.append(script);
  return done.future;
}
