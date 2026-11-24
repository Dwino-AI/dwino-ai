// FallbackModelFileStore: OPFS (primary) throws -> Cache Storage (secondary); reads look in both (spec:
// startup-loading-and-browser-capability-rework, task 3.18, Requirement 2.18). Fakes stand in for the two web
// stores, which need a browser.
import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/core/models/model_downloader.dart' show CancelToken;
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// A memory store whose calls throw while [broken] is true. Counts calls.
class _FakeStore extends MemoryModelFileStore {
  _FakeStore() : super(persistent: true);

  bool broken = false;
  int calls = 0;

  void _check() {
    calls++;
    if (broken) throw StateError('no OPFS');
  }

  @override
  Future<int> partialLength(String id) async {
    _check();
    return super.partialLength(id);
  }

  @override
  Future<PartSink> openPart(String id, {required bool append}) async {
    _check();
    return super.openPart(id, append: append);
  }

  @override
  Stream<List<int>> readPart(String id) {
    _check();
    return super.readPart(id);
  }

  @override
  Future<void> commit(String id) async {
    _check();
    return super.commit(id);
  }

  @override
  Future<Map<String, String>> readManifest() async {
    _check();
    return super.readManifest();
  }

  @override
  Future<void> recordInManifest(String id, String sha256) async {
    _check();
    return super.recordInManifest(id, sha256);
  }

  @override
  Future<bool> hasFile(String id) async {
    _check();
    return super.hasFile(id);
  }

  @override
  Future<Uint8List> readFile(String id) async {
    _check();
    return super.readFile(id);
  }

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) async {
    _check();
    return super.sha256OfPart(id, onProgress: onProgress, cancel: cancel);
  }
}

Future<void> _write(ModelFileStore store, String id, List<int> bytes) async {
  final sink = await store.openPart(id, append: false);
  await sink.add(bytes);
  await sink.close();
  await store.commit(id);
  await store.recordInManifest(id, 'sha-$id');
}

Future<List<int>> _readAll(Stream<List<int>> s) async => [await for (final c in s) ...c];

void main() {
  late _FakeStore opfs, cache;
  late FallbackModelFileStore store;

  setUp(() {
    opfs = _FakeStore();
    cache = _FakeStore();
    store = FallbackModelFileStore(opfs, cache);
  });

  test('with OPFS working, files go to OPFS only', () async {
    await _write(store, 'a', [1, 2, 3]);
    expect(await opfs.hasFile('a'), isTrue);
    expect(await cache.hasFile('a'), isFalse);
    expect(await opfs.readFile('a'), [1, 2, 3]);
    expect(await store.readManifest(), {'a': 'sha-a'});
  });

  test('when OPFS throws the write lands in Cache Storage and a read finds it', () async {
    opfs.broken = true;
    await _write(store, 'a', [1, 2, 3, 4]);
    expect(await cache.hasFile('a'), isTrue);
    expect(await store.hasFile('a'), isTrue);
    expect(await cache.readFile('a'), [1, 2, 3, 4]);
    expect(await store.readManifest(), {'a': 'sha-a'});
  });

  test('a file stored in Cache Storage is still read after OPFS works again', () async {
    opfs.broken = true;
    await _write(store, 'a', [9, 9]);
    opfs.broken = false;
    expect(await store.hasFile('a'), isTrue);
    expect(await cache.readFile('a'), [9, 9]);
    expect(await store.readManifest(), {'a': 'sha-a'});
  });

  test('reads check OPFS first, then Cache Storage', () async {
    await _write(opfs, 'a', [1]);
    await _write(cache, 'b', [2]);
    expect(await store.hasFile('a'), isTrue);
    expect(await store.hasFile('b'), isTrue);
    expect(await store.readManifest(), {'a': 'sha-a', 'b': 'sha-b'});
  });

  test('a partial download in Cache Storage is resumed there and committed there', () async {
    await cache.openPart('a', append: false).then((s) async {
      await s.add([1, 2]);
      await s.close();
    });
    expect(await store.partialLength('a'), 2);
    final sink = await store.openPart('a', append: true);
    await sink.add([3]);
    await sink.close();
    expect(await _readAll(store.readPart('a')), [1, 2, 3]);
    await store.commit('a');
    expect(await cache.readFile('a'), [1, 2, 3]);
    expect(await opfs.hasFile('a'), isFalse);
  });

  test('a fresh start removes an older part left in the other store', () async {
    await cache.openPart('a', append: false).then((s) async {
      await s.add([7, 7, 7]);
      await s.close();
    });
    final sink = await store.openPart('a', append: false);
    await sink.add([1]);
    await sink.close();
    expect(await cache.partialLength('a'), 0);
    expect(await opfs.partialLength('a'), 1);
  });

  test('delete removes the file from both stores', () async {
    await _write(opfs, 'a', [1]);
    await _write(cache, 'a', [1]);
    await store.delete('a');
    expect(await opfs.hasFile('a'), isFalse);
    expect(await cache.hasFile('a'), isFalse);
    expect(await store.readManifest(), isEmpty);
  });

  test('reports persistent and has no file path', () async {
    expect(store.persistent, isTrue);
    expect(await store.pathOf('a'), isNull);
  });

  test('when both stores throw the error reaches the caller', () async {
    opfs.broken = true;
    cache.broken = true;
    await expectLater(store.openPart('a', append: false), throwsStateError);
    await expectLater(store.sha256OfPart('a'), throwsStateError);
    await expectLater(store.hasFile('a'), throwsStateError);
    await expectLater(store.partialLength('a'), throwsStateError);
  });

  test('a missing file is a missing file, not a memory store', () async {
    expect(await store.hasFile('nope'), isFalse);
    expect(store.primary, isA<_FakeStore>());
  });

  group('web wiring (source check)', () {
    final web = File('lib/core/models/store/model_store_web.dart').readAsStringSync();
    final stub = File('lib/core/models/store/model_store_stub.dart').readAsStringSync();

    test('the web store is OPFS with Cache Storage behind it, with no probe, memory store or capability call', () {
      expect(web, contains('FallbackModelFileStore(OpfsModelFileStore(), CacheStorageModelFileStore())'));
      expect(web, isNot(contains('MemoryModelFileStore')));
      expect(web, isNot(contains('.ensure(')));
      expect(web, isNot(contains('CapabilityController')));
      expect(web, isNot(contains('probeRunner')));
      expect(stub, contains('MemoryModelFileStore'));
    });

    test('Cache Storage writes parts as separate 8 MiB entries and commit joins them into one entry', () {
      expect(web, contains('_flushBytes = 8 * 1024 * 1024'));
      expect(web, contains('if (_buffer.length >= CacheStorageModelFileStore._flushBytes) await _flush();'));
      expect(web, contains("(_next++).toString().padLeft(8, '0')"));
      expect(web, contains('cache.put(_fileKey(id).toJS, web.Response(web.Blob(blobs.toJS)))'));
      // The part entries are removed after the final entry is stored.
      final cacheClass = web.indexOf('class CacheStorageModelFileStore');
      final put = web.indexOf('web.Blob(blobs.toJS)', cacheClass);
      expect(put, greaterThan(cacheClass));
      expect(web.indexOf('await deletePart(id);', put), greaterThan(put));
    });
  });

  group('Retrieval_Index (web) source check', () {
    final files = [
      'lib/core/search/sqlite_retrieval_index.dart',
      'lib/core/search/retrieval_index.dart',
      'lib/core/search/storage/index_storage_web.dart',
    ];

    test('the app opens the index only through sqlite_async and has no probe, ensure call or memory fallback', () {
      final sqlite = File(files[0]).readAsStringSync();
      expect(sqlite, contains("package:sqlite_async/sqlite_async.dart"));
      for (final path in files) {
        final code = [
          for (final line in File(path).readAsLinesSync())
            if (!line.trimLeft().startsWith('//')) line,
        ].join('\n');
        expect(code, isNot(contains('.ensure(')), reason: path);
        expect(code, isNot(contains('Probe')), reason: path);
        expect(code, isNot(contains('MemoryModelFileStore')), reason: path);
        expect(code, isNot(contains(':memory:')), reason: path);
        expect(code, isNot(contains('openInMemory')), reason: path);
        expect(code, isNot(contains('inMemory')), reason: path);
      }
    });
  });
}
