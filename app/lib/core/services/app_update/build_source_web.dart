import 'dart:js_interop';

import 'package:dwino_ai/core/services/app_update/update_logic.dart';
import 'package:web/web.dart' as web;

/// The `version.json` of the web host, requested from the `<base href>` root whatever the route and read around the
/// browser cache. Null when it cannot be read or is not a version file.
Future<BuildIdentity?> readDeployedBuild() async {
  try {
    final url = versionFileUrl(web.document.baseURI, DateTime.now().millisecondsSinceEpoch);
    final response = await web.window
        .fetch(url.toString().toJS, web.RequestInit(cache: 'no-store'))
        .toDart
        .timeout(const Duration(seconds: 8));
    if (!response.ok) return null;
    final body = (await response.text().toDart).toDart;
    return parseBuildIdentity(body);
  } catch (_) {
    return null;
  }
}

void reloadApp() => web.window.location.reload();
