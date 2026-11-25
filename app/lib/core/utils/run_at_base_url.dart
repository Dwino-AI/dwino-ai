// Runs the creation of a MediaPipe web task with the page URL set to the base URL: web on the web, a plain call on
// native.
export 'package:dwino_ai/core/utils/run_at_base_url_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/utils/run_at_base_url_web.dart'
    show runAtBaseUrl;
