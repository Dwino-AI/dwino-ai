// The identity of the deployed web build: the content of `version.json`, which `flutter build web` writes with the
// app name, version and build number (a deployment must raise the build number).
export 'package:dwino_ai/core/services/app_update/build_source_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/services/app_update/build_source_web.dart'
    show readDeployedBuild, reloadApp;
