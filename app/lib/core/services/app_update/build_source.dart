// The identity of the deployed web build: the version and build number in `version.json`, which `flutter build web`
// writes (a deployment must raise the build number).
export 'package:dwino_ai/core/services/app_update/build_source_stub.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/services/app_update/build_source_web.dart'
    show readDeployedBuild, reloadApp;
