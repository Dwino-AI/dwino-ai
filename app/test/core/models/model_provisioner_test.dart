import 'dart:typed_data';

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_manifest.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_fetcher.dart';

class _Space implements FreeSpaceProbe {
  final int? free;
  _Space(this.free);
  @override
  Future<int?> freeBytes() async => free;
}

ModelSpec _spec(String id, Uint8List bytes, {String? sha}) => ModelSpec(
  id: id,
  url: Uri.parse('https://example.test/$id'),
  sha256: sha ?? sha256Of(bytes),
  sizeBytes: bytes.length,
);

void main() {
  final a = bytesOf(1000, 1), b = bytesOf(500, 2);
  final specA = _spec('a.onnx', a), specB = _spec('b.onnx', b);

  ModelProvisioner make(MemoryModelFileStore store, {int? free = 1 << 40, List<AnalyticsEvent>? events}) {
    final fetcher = _Multi({'a.onnx': a, 'b.onnx': b});
    return ModelProvisioner(store: store, fetcher: fetcher, space: _Space(free), onEvent: events?.add);
  }

  test('downloads every file, reports ready and sends start and complete events', () async {
    final events = <AnalyticsEvent>[];
    final store = MemoryModelFileStore();
    final p = make(store, events: events);
    await p.refresh([specA, specB]);
    expect(p.states['a.onnx']!.status, FileStatus.missing);
    expect(await p.start([specA, specB]), isA<PreflightOk>());
    expect(p.states.values.map((s) => s.status), everyElement(FileStatus.ready));
    expect(events.map((e) => e.name), ['download_start', 'download_complete', 'download_start', 'download_complete']);
    expect(await p.check([specA, specB]), isA<PreflightNothingToDo>());
  });

  test('less free space than size plus 100 MB starts nothing', () async {
    final store = MemoryModelFileStore();
    final p = make(store, free: 1500 + ModelProvisioner.spaceMarginBytes - 1);
    await p.refresh([specA, specB]);
    final result = await p.start([specA, specB]);
    expect(result, isA<PreflightInsufficientSpace>());
    expect((result as PreflightInsufficientSpace).requiredBytes, 1500 + ModelProvisioner.spaceMarginBytes);
    expect(await store.partialLength('a.onnx'), 0);
    expect(p.states['a.onnx']!.status, FileStatus.missing);
  });

  test('unknown free space skips the check', () async {
    final p = make(MemoryModelFileStore(), free: null);
    await p.refresh([specA]);
    expect(await p.start([specA]), isA<PreflightOk>());
  });

  test('a metered connection needs confirmation first', () async {
    final p = make(MemoryModelFileStore());
    await p.refresh([specA]);
    final first = await p.start([specA], onMeteredConnection: true);
    expect(first, isA<PreflightConfirmMetered>());
    expect(p.states['a.onnx']!.status, FileStatus.missing);
    expect(await p.start([specA], onMeteredConnection: true, confirmedMetered: true), isA<PreflightOk>());
    expect(p.states['a.onnx']!.status, FileStatus.ready);
  });

  test('a corrupt file is reported and a failed event carries the code', () async {
    final events = <AnalyticsEvent>[];
    final p = make(MemoryModelFileStore(), events: events);
    final bad = _spec('a.onnx', a, sha: sha256Of(b));
    await p.refresh([bad]);
    await p.start([bad]);
    expect(p.states['a.onnx']!.status, FileStatus.corrupt);
    expect(events.last.params['error_code'], 'checksum');
  });

  test('a changed checksum in Remote_Config makes a stored file missing again', () async {
    final store = MemoryModelFileStore();
    final p = make(store);
    await p.refresh([specA]);
    await p.start([specA]);
    final replaced = _spec('a.onnx', a, sha: sha256Of(b));
    await p.refresh([replaced]);
    expect(p.states['a.onnx']!.status, FileStatus.missing);
  });

  test('cancel keeps the partial file and the next start resumes', () async {
    final store = MemoryModelFileStore();
    final fetcher = FakeFetcher(a, chunkSize: 100);
    var tick = 0;
    // The clock advances a second per read, so every chunk reports progress.
    final p = ModelProvisioner(
      store: store,
      fetcher: fetcher,
      space: _Space(null),
      now: () => DateTime.utc(2026).add(Duration(seconds: tick++)),
    );
    await p.refresh([specA]);
    final sub = p.changes.listen((s) {
      if (s['a.onnx']!.received >= 300) p.cancel();
    });
    await p.start([specA]);
    await sub.cancel();
    final kept = await store.partialLength('a.onnx');
    expect(kept, inInclusiveRange(300, 1000));
    expect(p.states['a.onnx']!.status, FileStatus.missing);
    await p.start([specA]);
    expect(fetcher.starts.last, kept);
    expect(p.states['a.onnx']!.status, FileStatus.ready);
  });

  test('manifest: URL overrides replace only the URL', () {
    const file = ModelPackFile(id: 'x.onnx', url: 'https://a/x', sha256: 'ab', sizeBytes: 3, required: true);
    final plain = modelSpecs([file], overrides: '');
    expect(plain.single.url.toString(), 'https://a/x');
    final over = modelSpecs([file], overrides: '{"x.onnx":"http://localhost/x"}');
    expect(over.single.url.toString(), 'http://localhost/x');
    expect(over.single.sha256, 'ab');
    expect(modelSpecs([file], overrides: 'nope').single.url.toString(), 'https://a/x');
  });
  test('manifest: a local server URL wins over the overrides and the production URL, and only in debug builds', () {
    const file = ModelPackFile(id: 'x.onnx', url: 'https://a/x', sha256: 'ab', sizeBytes: 3, required: true);
    final local = localModelUrls(
      debug: true,
      defines: const {'x.onnx': ' http://localhost:8765/x.onnx ', 'y.onnx': ''},
    );
    expect(local, {'x.onnx': 'http://localhost:8765/x.onnx'});
    final spec = modelSpecs([file], overrides: '{"x.onnx":"http://other/x"}', local: local).single;
    expect(spec.url.toString(), 'http://localhost:8765/x.onnx');
    expect(spec.sha256, 'ab', reason: 'the checksum still comes from Remote_Config');
    expect(localModelUrls(debug: false, defines: const {'x.onnx': 'http://localhost/x'}), isEmpty);
    expect(modelSpecs([file], local: const {}).single.url.toString(), 'https://a/x');
  });
  test('manifest: on Android a localhost server is reached through the emulator host address', () {
    const defines = {
      'a.onnx': 'http://localhost:8765/a.onnx',
      'b.onnx': 'http://127.0.0.1:8765/b.onnx',
      'c.onnx': 'http://192.168.1.20:8765/c.onnx',
      'd.onnx': 'https://example.test/d.onnx',
    };
    expect(localModelUrls(debug: true, android: true, defines: defines), {
      'a.onnx': 'http://10.0.2.2:8765/a.onnx',
      'b.onnx': 'http://10.0.2.2:8765/b.onnx',
      'c.onnx': 'http://192.168.1.20:8765/c.onnx',
      'd.onnx': 'https://example.test/d.onnx',
    });
    expect(localModelUrls(debug: true, android: false, defines: defines)['a.onnx'], 'http://localhost:8765/a.onnx');
  });
}

class _Multi implements RangeFetcher {
  final Map<String, Uint8List> files;
  _Multi(this.files);
  @override
  Future<FetchResponse> open(Uri url, {int? start}) =>
      FakeFetcher(files[url.pathSegments.last]!, chunkSize: 100).open(url, start: start);
}
