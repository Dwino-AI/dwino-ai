// Preservation tests (spec onboarding-age-and-on-device-model-fixes, task 2, clauses 3.7 and 3.11).
// They pass on the unfixed code and must pass after the fix. They avoid `readFile`, which the fix removes.
import 'dart:io';

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/store/model_store_io.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/models/fake_fetcher.dart';

/// Records the order of the store calls that end a download.
class _LoggingStore extends MemoryModelFileStore {
  final List<String> calls = [];
  @override
  Future<void> commit(String id) {
    calls.add('commit');
    return super.commit(id);
  }

  @override
  Future<void> recordInManifest(String id, String sha256) {
    calls.add('manifest');
    return super.recordInManifest(id, sha256);
  }
}

ModelSpec _spec(List<int> bytes, {String? sha}) => ModelSpec(
  id: 'm.onnx',
  url: Uri.parse('https://example.test/m.onnx'),
  sha256: sha ?? sha256Of(bytes),
  sizeBytes: bytes.length,
);

void main() {
  final source = bytesOf(3000, 5);

  test('the manifest is written after the file is committed', () async {
    final store = _LoggingStore();
    final out = await ModelDownloader(store: store, fetcher: FakeFetcher(source)).download(_spec(source));
    expect(out, isA<DownloadReady>());
    expect(store.calls, ['commit', 'manifest']);
  });

  test('a checksum mismatch deletes the part, stores nothing and offers a retry', () async {
    final store = _LoggingStore();
    final out = await ModelDownloader(
      store: store,
      fetcher: FakeFetcher(source),
    ).download(_spec(source, sha: sha256Of(bytesOf(10))));
    expect(out, isA<DownloadCorrupt>());
    expect(await store.partialLength('m.onnx'), 0);
    expect(await store.hasFile('m.onnx'), isFalse);
    expect(store.calls, isEmpty);
  });

  group('native store (Android, iOS, macOS)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('model_store_test'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('the stored model is one file in application storage and pathOf returns its path', () async {
      final store = IoModelFileStore(dir);
      final out = await ModelDownloader(store: store, fetcher: FakeFetcher(source)).download(_spec(source));
      expect(out, isA<DownloadReady>());
      final path = await store.pathOf('m.onnx');
      expect(path, '${dir.path}/m.onnx');
      expect(File(path!).readAsBytesSync(), source);
      final names = dir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort();
      expect(names, ['m.onnx', 'manifest.json']);
      expect(await store.readManifest(), {'m.onnx': sha256Of(source)});
    });

    test('a checksum mismatch leaves no file behind', () async {
      final store = IoModelFileStore(dir);
      final out = await ModelDownloader(
        store: store,
        fetcher: FakeFetcher(source),
      ).download(_spec(source, sha: sha256Of(bytesOf(10))));
      expect(out, isA<DownloadCorrupt>());
      expect(dir.listSync(), isEmpty);
    });
  });
}
