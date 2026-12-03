import 'dart:js_interop';

import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:web/web.dart' as web;

/// Enters or leaves the browser's full screen. Must be called from a user gesture to enter (the button tap). Does
/// nothing where the browser has no Fullscreen API (Safari on iPhone) or is already in the requested state.
void setBrowserFullscreen(bool on) {
  final doc = web.document;
  if (!doc.fullscreenEnabled) return;
  final active = doc.fullscreenElement != null;
  if (on == active) return;
  void failed(Object e, [StackTrace? s]) =>
      AppLog.warning(LogCode.browserFullscreenFailed, error: e, stackTrace: s, detail: on ? 'enter' : 'exit');
  try {
    final request = on ? doc.documentElement?.requestFullscreen() : doc.exitFullscreen();
    request?.toDart.then((_) {}, onError: failed);
  } on Object catch (e, s) {
    failed(e, s);
  }
}

/// Calls [onExit] whenever the browser leaves full screen (the Esc key, the browser's own controls, or
/// [setBrowserFullscreen]). Returns the function that stops listening.
void Function() onBrowserFullscreenExit(void Function() onExit) {
  final listener = ((web.Event _) {
    if (web.document.fullscreenElement == null) onExit();
  }).toJS;
  web.document.addEventListener('fullscreenchange', listener);
  return () => web.document.removeEventListener('fullscreenchange', listener);
}
