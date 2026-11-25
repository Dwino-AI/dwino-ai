import 'dart:js_interop';

import 'package:dwino_ai/core/utils/base_url_runner.dart';
import 'package:web/web.dart' as web;

class _BrowserHistory implements PageHistory {
  @override
  String get href => web.window.location.href;

  @override
  String get baseUri => web.document.baseURI;

  @override
  Object? get state => web.window.history.state;

  @override
  void replace(Object? state, String url) => web.window.history.replaceState(state.jsify(), '', url);
}

final BaseUrlRunner _runner = BaseUrlRunner(_BrowserHistory());

/// Runs [open], which creates a MediaPipe web task, with the page URL set to the `<base href>` URL.
///
/// `mediapipe_core` 0.4.x resolves its asset URLs (`task_bridge.js`, `worker.js`, the runtime) against `Uri.base`,
/// which on web is the page URL. On a route such as `/settings` that yields `/settings/assets/...`, which the host
/// answers with index.html, so the task fails to open. While [open] runs, the page URL is replaced (not pushed, and
/// with `history.state` kept) by the base URL. Afterwards the original URL is restored, unless the page navigated in
/// the meantime. Concurrent calls share one replacement and the last one to finish restores.
///
/// Trade-off: the address bar briefly shows the base URL while a model opens. Remove this helper once the package
/// resolves against `document.baseURI`. If it proves fragile, fork `mediapipe_core` (a pure Dart patch; its hooks
/// download prebuilt pinned native libraries).
Future<T> runAtBaseUrl<T>(Future<T> Function() open) => _runner.run(open);
