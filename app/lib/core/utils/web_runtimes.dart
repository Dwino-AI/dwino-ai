// Where the browser runtimes (onnxruntime-web, MediaPipe) load from. By default they come from their CDNs. A build
// started with `--dart-define=LOCAL_WEB_RUNTIMES=true` uses the copies under `app/web/onnxruntime/` and
// `app/web/mediapipe/` instead (see web/README.md), which is much faster during development. Native ignores all of it.
export 'package:dwino_ai/core/utils/web_runtimes_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/utils/web_runtimes_web.dart'
    show configureWebRuntimes, ensureOnnxRuntimeLoaded;
