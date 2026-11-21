import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:dwino_ai/core/models/model_store.dart';
import 'package:web/web.dart' as web;

/// Origin Private File System where the browser has it, otherwise memory for this run (the screen says so).
Future<ModelFileStore> createPlatformModelStore() async {
  try {
    final storage = (globalContext['navigator'] as JSObject?)?['storage'] as JSObject?;
    if (storage == null || !storage.has('getDirectory')) return MemoryModelFileStore();
    final root = await web.window.navigator.storage.getDirectory().toDart;
    final dir = await root.getDirectoryHandle('models', web.FileSystemGetDirectoryOptions(create: true)).toDart;
    return OpfsModelFileStore(dir);
  } catch (_) {
    return MemoryModelFileStore();
  }
}

/// The browser reports an estimate of quota and usage.
FreeSpaceProbe createFreeSpaceProbe() => _WebFreeSpace();

class _WebFreeSpace implements FreeSpaceProbe {
  @override
  Future<int?> freeBytes() async {
    try {
      final estimate = await web.window.navigator.storage.estimate().toDart;
      final quota = estimate.quota, usage = estimate.usage;
      return quota - usage;
    } catch (_) {
      return null;
    }
  }
}

class OpfsModelFileStore implements ModelFileStore {
  final web.FileSystemDirectoryHandle dir;
  OpfsModelFileStore(this.dir);

  @override
  bool get persistent => true;

  Future<web.FileSystemFileHandle?> _handle(String name, {bool create = false}) async {
    try {
      return await dir.getFileHandle(name, web.FileSystemGetFileOptions(create: create)).toDart;
    } catch (_) {
      return null;
    }
  }

  Future<web.File?> _file(String name) async => (await (await _handle(name))?.getFile().toDart);

  @override
  Future<int> partialLength(String id) async => (await _file('$id.part'))?.size ?? 0;

  @override
  Future<PartSink> openPart(String id, {required bool append}) async {
    final handle = (await _handle('$id.part', create: true))!;
    final size = append ? (await handle.getFile().toDart).size : 0;
    final writable = await handle.createWritable(web.FileSystemCreateWritableOptions(keepExistingData: append)).toDart;
    if (append) await writable.seek(size).toDart;
    return _OpfsSink(writable);
  }

  @override
  Stream<List<int>> readPart(String id) async* {
    final file = await _file('$id.part');
    if (file == null) return;
    const chunk = 1024 * 1024;
    for (var start = 0; start < file.size; start += chunk) {
      final end = start + chunk > file.size ? file.size : start + chunk;
      final buffer = await file.slice(start, end).arrayBuffer().toDart;
      yield buffer.toDart.asUint8List();
    }
  }

  @override
  Future<void> commit(String id) async {
    final part = await _file('$id.part');
    if (part == null) return;
    // OPFS has no portable rename: copy the part into the final file, then delete the part.
    final target = (await _handle(id, create: true))!;
    final writable = await target.createWritable().toDart;
    await writable.write(part as JSAny).toDart;
    await writable.close().toDart;
    await deletePart(id);
  }

  Future<void> _remove(String name) async {
    try {
      await dir.removeEntry(name).toDart;
    } catch (_) {}
  }

  @override
  Future<void> deletePart(String id) => _remove('$id.part');

  @override
  Future<void> delete(String id) async {
    await _remove('$id.part');
    await _remove(id);
    final manifest = await readManifest()
      ..remove(id);
    await _writeManifest(manifest);
  }

  @override
  Future<Map<String, String>> readManifest() async {
    try {
      final file = await _file('manifest.json');
      if (file == null) return {};
      final decoded = jsonDecode((await file.text().toDart).toDart);
      return decoded is Map ? {for (final e in decoded.entries) '${e.key}': '${e.value}'} : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeManifest(Map<String, String> manifest) async {
    final handle = (await _handle('manifest.json', create: true))!;
    final writable = await handle.createWritable().toDart;
    await writable.write(jsonEncode(manifest).toJS).toDart;
    await writable.close().toDart;
  }

  @override
  Future<void> recordInManifest(String id, String sha256) async {
    final manifest = await readManifest();
    manifest[id] = sha256;
    await _writeManifest(manifest);
  }

  @override
  Future<bool> hasFile(String id) async => await _handle(id) != null;

  @override
  Future<Uint8List> readFile(String id) async {
    final file = await _file(id);
    if (file == null) throw StateError('missing');
    return (await file.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<String?> pathOf(String id) async => null;
}

class _OpfsSink implements PartSink {
  final web.FileSystemWritableFileStream _writable;
  _OpfsSink(this._writable);

  @override
  Future<void> add(List<int> bytes) async {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    await _writable.write(data.toJS).toDart;
  }

  @override
  Future<void> close() async => _writable.close().toDart;
}
