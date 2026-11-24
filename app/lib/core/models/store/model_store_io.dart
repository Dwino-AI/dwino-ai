import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:disk_space_plus/disk_space_plus.dart';
import 'package:dwino_ai/core/models/model_downloader.dart' show CancelToken;
import 'package:dwino_ai/core/models/model_handle.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:path_provider/path_provider.dart';

/// Android, iOS and macOS: `<applicationSupport>/models/`.
Future<ModelFileStore> createPlatformModelStore() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/models');
  await dir.create(recursive: true);
  return IoModelFileStore(dir);
}

FreeSpaceProbe createFreeSpaceProbe() => _IoFreeSpace();

class _IoFreeSpace implements FreeSpaceProbe {
  @override
  Future<int?> freeBytes() async {
    try {
      final base = await getApplicationSupportDirectory();
      final mb = await DiskSpacePlus().getFreeDiskSpaceForPath(base.path);
      return mb == null ? null : (mb * 1024 * 1024).floor();
    } catch (_) {
      // macOS has no implementation of the plugin, so the check is skipped there.
      return null;
    }
  }
}

class IoModelFileStore implements ModelFileStore {
  final Directory dir;
  IoModelFileStore(this.dir);

  File _final(String id) => File('${dir.path}/$id');
  File _part(String id) => File('${dir.path}/$id.part');
  File get _manifestFile => File('${dir.path}/manifest.json');

  @override
  bool get persistent => true;

  @override
  Future<int> partialLength(String id) async {
    final f = _part(id);
    return await f.exists() ? await f.length() : 0;
  }

  @override
  Future<PartSink> openPart(String id, {required bool append}) async =>
      _IoSink(_part(id).openWrite(mode: append ? FileMode.append : FileMode.write));

  @override
  Stream<List<int>> readPart(String id) => _part(id).openRead();

  @override
  Future<void> commit(String id) async {
    final target = _final(id);
    if (await target.exists()) await target.delete();
    await _part(id).rename(target.path);
  }

  @override
  Future<void> deletePart(String id) async {
    final f = _part(id);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> delete(String id) async {
    await deletePart(id);
    final f = _final(id);
    if (await f.exists()) await f.delete();
    final manifest = await readManifest()
      ..remove(id);
    await _writeManifest(manifest);
  }

  @override
  Future<Map<String, String>> readManifest() async {
    try {
      final decoded = jsonDecode(await _manifestFile.readAsString());
      return decoded is Map ? {for (final e in decoded.entries) '${e.key}': '${e.value}'} : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeManifest(Map<String, String> manifest) async {
    final tmp = File('${_manifestFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(manifest), flush: true);
    await tmp.rename(_manifestFile.path);
  }

  @override
  Future<void> recordInManifest(String id, String sha256) async {
    final manifest = await readManifest();
    manifest[id] = sha256;
    await _writeManifest(manifest);
  }

  @override
  Future<bool> hasFile(String id) => _final(id).exists();

  @override
  Future<ModelHandle?> openUrl(String id) async => null;

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) =>
      sha256OfFileInIsolate(_part(id).path, onProgress: onProgress, cancel: cancel);

  @override
  Future<String?> pathOf(String id) async => _final(id).path;
}

/// SHA-256 of the file at [path], hashed in a separate isolate with 1 MiB reads. Progress is sent at most every
/// 100 ms. Throws [StateError] when [cancel] is cancelled; the isolate is killed.
Future<String> sha256OfFileInIsolate(
  String path, {
  void Function(int verified)? onProgress,
  CancelToken? cancel,
}) async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn(_hashEntry, [port.sendPort, path]);
  final poll = Timer.periodic(const Duration(milliseconds: 100), (_) {
    if (cancel?.isCancelled ?? false) port.sendPort.send(const ['cancelled']);
  });
  try {
    await for (final message in port) {
      final m = message as List;
      switch (m[0]) {
        case 'progress':
          onProgress?.call(m[1] as int);
        case 'done':
          return m[1] as String;
        case 'cancelled':
          throw StateError('cancelled');
        default:
          throw FileSystemException('${m[1]}', path);
      }
    }
    throw StateError('hash isolate ended');
  } finally {
    poll.cancel();
    isolate.kill(priority: Isolate.immediate);
    port.close();
  }
}

void _hashEntry(List<Object> args) {
  final out = args[0] as SendPort;
  RandomAccessFile? file;
  try {
    file = File(args[1] as String).openSync();
    final sink = _DigestSink();
    final input = sha256.startChunkedConversion(sink);
    final clock = Stopwatch()..start();
    var verified = 0, lastReport = -100;
    for (;;) {
      final chunk = file.readSync(1024 * 1024);
      if (chunk.isEmpty) break;
      input.add(chunk);
      verified += chunk.length;
      if (clock.elapsedMilliseconds - lastReport >= 100) {
        lastReport = clock.elapsedMilliseconds;
        out.send(['progress', verified]);
      }
    }
    input.close();
    out.send(['progress', verified]);
    out.send(['done', sink.value.toString()]);
  } catch (e) {
    out.send(['error', e.toString()]);
  } finally {
    file?.closeSync();
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class _IoSink implements PartSink {
  final IOSink _sink;
  _IoSink(this._sink);
  @override
  Future<void> add(List<int> bytes) async => _sink.add(bytes);
  @override
  Future<void> close() => _sink.close();
}
