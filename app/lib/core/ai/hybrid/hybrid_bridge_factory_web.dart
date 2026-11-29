import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/web_hybrid_bridge.dart';

/// The version of the `firebase-app.js` module that FlutterFire loaded (`SDK_VERSION` of `window.firebase_core`).
String _loadedSdkVersion() {
  final core = globalContext['firebase_core'];
  final version = core.isA<JSObject>() ? (core as JSObject)['SDK_VERSION'] : null;
  if (version.isA<JSString>()) return (version as JSString).toDart;
  throw StateError('firebase_not_initialised');
}

HybridBridge createPlatformHybridBridge({required String backend, required String location}) =>
    WebHybridBridge(sdkVersion: _loadedSdkVersion, backend: backend, location: location);
