@TestOn('chrome')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// Runs `web/hash_worker.js` on [bytes] (as a Blob) and returns its final reply.
Future<JSObject> _runWorker(String url, Uint8List bytes) async {
  final worker = web.Worker(url.toJS);
  final reply = Completer<JSObject>();
  worker.onmessage = ((web.MessageEvent e) {
    final data = e.data as JSObject;
    if ((data['type'] as JSString).toDart != 'progress' && !reply.isCompleted) reply.complete(data);
  }).toJS;
  worker.onerror = ((web.Event e) => reply.completeError('worker error')).toJS;
  final request = JSObject()
    ..['kind'] = 'blob'.toJS
    ..['blob'] = web.Blob([bytes.toJS].toJS);
  worker.postMessage(request);
  try {
    return await reply.future.timeout(const Duration(seconds: 20));
  } finally {
    worker.terminate();
  }
}

Future<String> _reference(Uint8List bytes) async {
  final subtle = (web.window as JSObject)['crypto'] as JSObject;
  final digest = await ((subtle['subtle'] as JSObject).callMethod<JSPromise<JSArrayBuffer>>(
    'digest'.toJS,
    'SHA-256'.toJS,
    bytes.toJS,
  )).toDart;
  return digest.toDart.asUint8List().map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

void main() {
  test('hash_worker.js matches crypto.subtle.digest', () async {
    final url = await _workerUrl();
    for (final size in [0, 1, 55, 56, 63, 64, 65, 1000, 2327524]) {
      final bytes = Uint8List.fromList(List.generate(size, (i) => (i * 31 + 7) & 255));
      final reply = await _runWorker(url, bytes);
      expect((reply['type'] as JSString).toDart, 'done', reason: 'size $size');
      expect((reply['hex'] as JSString).toDart, await _reference(bytes), reason: 'size $size');
    }
  });
}

/// The test server serves `test/` only; `test/web/hash_worker.js` is a symlink to `web/hash_worker.js`.
Future<String> _workerUrl() async {
  final url = Uri.base.resolve('/web/hash_worker.js').toString();
  final r = await web.window.fetch(url.toJS).toDart;
  if (!r.ok || !(await r.text().toDart).toDart.contains('class Sha256')) fail('hash_worker.js is not served');
  return url;
}
