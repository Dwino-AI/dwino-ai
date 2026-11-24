import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:dwino_ai/core/models/model_downloader.dart' show CancelToken;
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:web/web.dart' as web;

/// SHA-256 of a stored file, computed in `hash_worker.js` (served next to `<base href>`). [source] names the file
/// for the worker (`{kind: 'opfs', name}` or `{kind: 'cache', cacheName, prefix}`). The worker is terminated after
/// the hash and on cancel. A missing or failing worker throws [VerifyUnavailable]; there is no main-thread fallback.
Future<String> sha256InWorker(
  Map<String, Object> source, {
  void Function(int verified)? onProgress,
  CancelToken? cancel,
}) async {
  final web.Worker worker;
  try {
    worker = web.Worker(Uri.parse(web.document.baseURI).resolve('hash_worker.js').toString().toJS);
  } catch (e) {
    throw VerifyUnavailable('$e');
  }
  final done = Completer<String>();
  void fail(Object error) {
    if (!done.isCompleted) done.completeError(error);
  }

  worker.onmessage = ((web.MessageEvent event) {
    final data = event.data as JSObject;
    switch ((data['type'] as JSString).toDart) {
      case 'progress':
        onProgress?.call((data['verified'] as JSNumber).toDartInt);
      case 'done':
        if (!done.isCompleted) done.complete((data['hex'] as JSString).toDart);
      default:
        fail(VerifyUnavailable((data['message'] as JSString?)?.toDart));
    }
  }).toJS;
  worker.onerror = ((web.Event _) => fail(VerifyUnavailable('worker failed to load'))).toJS;
  final poll = Timer.periodic(const Duration(milliseconds: 100), (_) {
    if (cancel?.isCancelled ?? false) fail(StateError('cancelled'));
  });
  try {
    worker.postMessage(source.jsify());
    return await done.future;
  } finally {
    poll.cancel();
    worker.terminate();
  }
}
