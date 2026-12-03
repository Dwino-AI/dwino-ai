// Real full screen of the browser window (Fullscreen API) for the web. Native platforms do nothing here: phones use
// the immersive system UI mode, and desktop apps keep their window.
export 'package:dwino_ai/core/utils/browser_fullscreen_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/utils/browser_fullscreen_web.dart'
    show setBrowserFullscreen, onBrowserFullscreenExit;
