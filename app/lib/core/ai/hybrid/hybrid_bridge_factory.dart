// The Hybrid_Bridge of the platform: native handlers on Android, iOS and macOS, the Firebase JS SDK on the web.
export 'hybrid_bridge_factory_stub.dart'
    if (dart.library.js_interop) 'hybrid_bridge_factory_web.dart'
    if (dart.library.io) 'hybrid_bridge_factory_io.dart';
