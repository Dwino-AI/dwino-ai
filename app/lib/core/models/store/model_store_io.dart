import 'dart:convert';
import 'dart:io';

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
      sha256OfChunks(readPart(id), onProgress: onProgress, cancel: cancel);

  @override
  Future<String?> pathOf(String id) async => _final(id).path;
}

class _IoSink implements PartSink {
  final IOSink _sink;
  _IoSink(this._sink);
  @override
  Future<void> add(List<int> bytes) async => _sink.add(bytes);
  @override
  Future<void> close() => _sink.close();
}
