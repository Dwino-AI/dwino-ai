import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// The `version.json` of the web host, read around the browser cache. Null when it cannot be read.
Future<String?> readDeployedBuild() async {
  try {
    final url = Uri.base.resolve('version.json?t=${DateTime.now().millisecondsSinceEpoch}');
    final response = await http
        .get(url, headers: const {'Cache-Control': 'no-cache'})
        .timeout(const Duration(seconds: 8));
    return response.statusCode == 200 ? response.body.trim() : null;
  } catch (_) {
    return null;
  }
}

void reloadApp() => web.window.location.reload();
