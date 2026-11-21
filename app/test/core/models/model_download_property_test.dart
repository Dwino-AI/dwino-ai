import 'dart:typed_data';

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import 'fake_fetcher.dart';

ModelSpec _spec(Uint8List source, {String? sha}) =>
    ModelSpec(id: 'm.onnx', url: Uri.parse('https://example.test/m.onnx'), sha256: sha ?? sha256Of(source), sizeBytes: source.length);

void main() {
  // Feature: dwino-ai-platform, Property 38: Model download is resumable and verified
  property('Feature: dwino-ai-platform, Property 38: resuming after any interruptions yields the source file', () {
    forAll(
      combine3(
        integer(min: 1, max: 600),
        list(integer(min: 0, max: 700), maxLength: 5),
        integer(min: 1, max: 40),
      ),
      (v) {
        final (size, cutList, chunk) = v;
        final source = bytesOf(size);
        final store = MemoryModelFileStore();
        final fetcher = FakeFetcher(source, cuts: cutList, chunkSize: chunk);
        final downloader = ModelDownloader(store: store, fetcher: fetcher);
        // Each interrupted attempt keeps its .part file; the attempt after the last cut has no cut.
        return _runToEnd(downloader, store, _spec(source), cutList.length + 1).then((outcome) async {
          expect(outcome, isA<DownloadReady>());
          expect(await store.readFile('m.onnx'), source);
          expect((await store.readManifest())['m.onnx'], sha256Of(source));
          // Resuming never fetches a byte twice: every served byte was stored.
          expect(fetcher.bytesServed, size);
        });
      },
    );
  });

  property('Feature: dwino-ai-platform, Property 38: without range support the file restarts and is still correct', () {
    forAll(combine2(integer(min: 1, max: 400), list(integer(min: 0, max: 300), maxLength: 3)), (v) {
      final (size, cutList) = v;
      final source = bytesOf(size);
      final store = MemoryModelFileStore();
      final fetcher = FakeFetcher(source, supportsRange: false, cuts: cutList);
      return _runToEnd(ModelDownloader(store: store, fetcher: fetcher), store, _spec(source), cutList.length + 1).then((
        outcome,
      ) async {
        expect(outcome, isA<DownloadReady>());
        expect(await store.readFile('m.onnx'), source);
      });
    });
  });

  property('Feature: dwino-ai-platform, Property 38: a checksum mismatch deletes the file and it is never used', () {
    forAll(combine2(integer(min: 1, max: 400), integer(min: 1, max: 30)), (v) {
      final (size, chunk) = v;
      final source = bytesOf(size);
      final tampered = Uint8List.fromList(source)..[size ~/ 2] ^= 0x55;
      final store = MemoryModelFileStore();
      final downloader = ModelDownloader(store: store, fetcher: FakeFetcher(tampered, chunkSize: chunk));
      return downloader.download(_spec(source)).then((outcome) async {
        expect(outcome, isA<DownloadCorrupt>());
        expect(await store.hasFile('m.onnx'), isFalse);
        expect(await store.partialLength('m.onnx'), 0);
        expect(await store.readManifest(), isEmpty);
      });
    });
  });
}

Future<DownloadOutcome> _runToEnd(ModelDownloader d, ModelFileStore store, ModelSpec spec, int attempts) async {
  DownloadOutcome? last;
  for (var i = 0; i < attempts + 1; i++) {
    last = await d.download(spec);
    if (last is DownloadReady) return last;
  }
  return last!;
}
