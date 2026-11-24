import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:dwino_ai/core/models/model_downloader.dart' show CancelToken;
import 'package:dwino_ai/core/models/model_handle.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/store/web_hash.dart';
import 'package:web/web.dart' as web;

/// Origin Private File System, with Cache Storage when an OPFS call throws. Chosen by catching the failure at the
/// point of use: no probe, no message, no memory fallback.
Future<ModelFileStore> createPlatformModelStore() async =>
    FallbackModelFileStore(OpfsModelFileStore(), CacheStorageModelFileStore());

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
  web.FileSystemDirectoryHandle? _dir;

  /// The `models` directory. Opened on first use; a failure here is the failure of the call that needed it.
  Future<web.FileSystemDirectoryHandle> _directory() async {
    final open = _dir;
    if (open != null) return open;
    final storage = (globalContext['navigator'] as JSObject?)?['storage'] as JSObject?;
    if (storage == null || !storage.has('getDirectory')) throw StateError('no OPFS');
    final root = await web.window.navigator.storage.getDirectory().toDart;
    return _dir = await root.getDirectoryHandle('models', web.FileSystemGetDirectoryOptions(create: true)).toDart;
  }

  @override
  bool get persistent => true;

  Future<web.FileSystemFileHandle?> _handle(String name, {bool create = false}) async {
    try {
      final dir = await _directory();
      return await dir.getFileHandle(name, web.FileSystemGetFileOptions(create: create)).toDart;
    } catch (_) {
      // A read finds nothing. A write reports the failure so the caller can use Cache Storage.
      if (create) rethrow;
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
    // Move the part file where the browser has `FileSystemFileHandle.move`; copy only when it is missing or throws.
    final source = await _handle('$id.part');
    if (source != null && (source as JSObject).has('move')) {
      try {
        await _remove(id);
        await source.callMethodVarArgs<JSPromise>('move'.toJS, [id.toJS]).toDart;
        return;
      } catch (_) {}
    }
    final target = (await _handle(id, create: true))!;
    final writable = await target.createWritable().toDart;
    await writable.write(part as JSAny).toDart;
    await writable.close().toDart;
    await deletePart(id);
  }

  Future<void> _remove(String name) async {
    try {
      await (await _directory()).removeEntry(name).toDart;
    } catch (_) {}
  }

  @override
  Future<void> deletePart(String id) => _remove('$id.part');

  @override
  Future<void> delete(String id) async {
    await _revoke(id);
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
  Future<ModelHandle?> openUrl(String id) async {
    final file = await _file(id);
    if (file == null) return null;
    final handle = _BlobUrlHandle(web.URL.createObjectURL(file), _handles[id] ??= {}, () => _handles.remove(id));
    _handles[id]!.add(handle);
    return handle;
  }

  final Map<String, Set<_BlobUrlHandle>> _handles = {};

  Future<void> _revoke(String id) async {
    for (final h in (_handles[id] ?? {}).toList()) {
      await h.release();
    }
  }

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) =>
      sha256InWorker({'kind': 'opfs', 'name': '$id.part'}, onProgress: onProgress, cancel: cancel);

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

/// Model files in Cache Storage, for browsers where OPFS throws. A `.part` file is a run of entries of up to
/// [_flushBytes] each (Cache Storage cannot append); `commit` joins them into one browser-held Blob.
class CacheStorageModelFileStore implements ModelFileStore {
  static const _cacheName = 'dwino-models';
  static const _prefix = '/__dwino_models__/';
  static const _flushBytes = 8 * 1024 * 1024;
  static const _manifestKey = '${_prefix}manifest.json';

  Future<web.Cache> _cache() => web.window.caches.open(_cacheName).toDart;

  String _fileKey(String id) => '$_prefix${Uri.encodeComponent(id)}';
  String _partPrefix(String id) => '${_fileKey(id)}.part/';

  Future<List<String>> _partKeys(web.Cache cache, String id) async {
    final prefix = _partPrefix(id);
    final keys = (await cache.keys().toDart).toDart
        .map((r) => Uri.parse(r.url).path)
        .where((p) => p.startsWith(prefix));
    return keys.toList()..sort();
  }

  Future<web.Response?> _match(web.Cache cache, String key) => cache.match(key.toJS).toDart;

  @override
  bool get persistent => true;

  @override
  Future<int> partialLength(String id) async {
    final cache = await _cache();
    var total = 0;
    for (final key in await _partKeys(cache, id)) {
      total += (await (await _match(cache, key))!.blob().toDart).size;
    }
    return total;
  }

  @override
  Future<PartSink> openPart(String id, {required bool append}) async {
    final cache = await _cache();
    final existing = await _partKeys(cache, id);
    if (!append) {
      for (final key in existing) {
        await cache.delete(key.toJS).toDart;
      }
    }
    return _CacheSink(cache, _partPrefix(id), append ? existing.length : 0);
  }

  @override
  Stream<List<int>> readPart(String id) async* {
    final cache = await _cache();
    for (final key in await _partKeys(cache, id)) {
      final response = await _match(cache, key);
      if (response != null) yield (await response.arrayBuffer().toDart).toDart.asUint8List();
    }
  }

  @override
  Future<void> commit(String id) async {
    final cache = await _cache();
    final blobs = <JSAny>[];
    for (final key in await _partKeys(cache, id)) {
      blobs.add(await (await _match(cache, key))!.blob().toDart);
    }
    await cache.put(_fileKey(id).toJS, web.Response(web.Blob(blobs.toJS))).toDart;
    await deletePart(id);
  }

  @override
  Future<void> deletePart(String id) async {
    final cache = await _cache();
    for (final key in await _partKeys(cache, id)) {
      await cache.delete(key.toJS).toDart;
    }
  }

  @override
  Future<void> delete(String id) async {
    for (final h in (_handles[id] ?? {}).toList()) {
      await h.release();
    }
    await deletePart(id);
    final cache = await _cache();
    await cache.delete(_fileKey(id).toJS).toDart;
    final manifest = await readManifest()
      ..remove(id);
    await _writeManifest(cache, manifest);
  }

  @override
  Future<Map<String, String>> readManifest() async {
    try {
      final response = await _match(await _cache(), _manifestKey);
      if (response == null) return {};
      final decoded = jsonDecode((await response.text().toDart).toDart);
      return decoded is Map ? {for (final e in decoded.entries) '${e.key}': '${e.value}'} : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeManifest(web.Cache cache, Map<String, String> manifest) =>
      cache.put(_manifestKey.toJS, web.Response(jsonEncode(manifest).toJS)).toDart;

  @override
  Future<void> recordInManifest(String id, String sha256) async {
    final manifest = await readManifest();
    manifest[id] = sha256;
    await _writeManifest(await _cache(), manifest);
  }

  @override
  Future<bool> hasFile(String id) async => await _match(await _cache(), _fileKey(id)) != null;

  @override
  Future<ModelHandle?> openUrl(String id) async {
    final response = await _match(await _cache(), _fileKey(id));
    if (response == null) return null;
    final blob = await response.blob().toDart;
    final handle = _BlobUrlHandle(web.URL.createObjectURL(blob), _handles[id] ??= {}, () => _handles.remove(id));
    _handles[id]!.add(handle);
    return handle;
  }

  final Map<String, Set<_BlobUrlHandle>> _handles = {};

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) =>
      sha256InWorker(
        {'kind': 'cache', 'cacheName': _cacheName, 'prefix': _partPrefix(id)},
        onProgress: onProgress,
        cancel: cancel,
      );

  @override
  Future<String?> pathOf(String id) async => null;
}

class _CacheSink implements PartSink {
  _CacheSink(this._cache, this._prefix, this._next);

  final web.Cache _cache;
  final String _prefix;
  int _next;
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  Future<void> _flush() async {
    if (_buffer.isEmpty) return;
    final bytes = _buffer.takeBytes();
    final key = '$_prefix${(_next++).toString().padLeft(8, '0')}';
    await _cache.put(key.toJS, web.Response(bytes.toJS)).toDart;
  }

  @override
  Future<void> add(List<int> bytes) async {
    _buffer.add(bytes);
    if (_buffer.length >= CacheStorageModelFileStore._flushBytes) await _flush();
  }

  @override
  Future<void> close() => _flush();
}

/// A `blob:` URL that [release] revokes. Removes itself from its store's set of outstanding handles.
class _BlobUrlHandle implements ModelHandle {
  _BlobUrlHandle(this.location, this._owner, this._onEmpty);

  @override
  final String location;
  final Set<_BlobUrlHandle> _owner;
  final void Function() _onEmpty;
  bool _released = false;

  @override
  Future<void> release() async {
    if (_released) return;
    _released = true;
    web.URL.revokeObjectURL(location);
    _owner.remove(this);
    if (_owner.isEmpty) _onEmpty();
  }
}
