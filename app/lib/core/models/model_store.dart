// Storage of the Model_Pack files (Requirement 30.8, design "Model provisioning"). Pure Dart interfaces.
import 'dart:typed_data';

/// Append-only writer of a partial file.
abstract interface class PartSink {
  /// Completes when the chunk is accepted; the downloader waits for it, which applies back-pressure.
  Future<void> add(List<int> bytes);
  Future<void> close();
}

/// Where model files live. Native: the application support directory. Web: Origin Private File System, with an
/// in-memory fallback.
///
/// A file is `ready` only when the final file exists and the manifest names the checksum that Remote_Config lists
/// now. The manifest is written after the file, so a half-written set is never used, and a model replaced in
/// Remote_Config downloads again.
abstract interface class ModelFileStore {
  /// False when files vanish with the page or the process (web without OPFS). The UI says so.
  bool get persistent;

  /// Bytes in the `.part` file of [id], or 0.
  Future<int> partialLength(String id);

  /// Opens the `.part` file. [append] false starts it from zero.
  Future<PartSink> openPart(String id, {required bool append});

  /// The `.part` content in chunks, for the streaming checksum.
  Stream<List<int>> readPart(String id);

  /// Replaces the final file with the `.part` file.
  Future<void> commit(String id);

  Future<void> deletePart(String id);

  /// Deletes the final file, its `.part` file and its manifest entry.
  Future<void> delete(String id);

  /// The checksum recorded for each stored final file.
  Future<Map<String, String>> readManifest();

  /// Records [sha256] for [id]. Called after [commit].
  Future<void> recordInManifest(String id, String sha256);

  Future<bool> hasFile(String id);

  /// The whole final file, for loading it into a session.
  Future<Uint8List> readFile(String id);

  /// A file system path for native sessions; null where there is none (web).
  Future<String?> pathOf(String id);
}

/// Free storage in bytes, or null when the platform cannot tell (the check is then skipped).
abstract interface class FreeSpaceProbe {
  Future<int?> freeBytes();
}

/// In-memory store: the web fallback and the test double.
class MemoryModelFileStore implements ModelFileStore {
  MemoryModelFileStore({this.persistent = false});

  final Map<String, BytesBuilder> _parts = {};
  final Map<String, Uint8List> _files = {};
  final Map<String, String> _manifest = {};

  @override
  final bool persistent;

  @override
  Future<int> partialLength(String id) async => _parts[id]?.length ?? 0;

  @override
  Future<PartSink> openPart(String id, {required bool append}) async {
    final builder = append ? (_parts[id] ??= BytesBuilder(copy: false)) : (_parts[id] = BytesBuilder(copy: false));
    return _MemorySink(builder);
  }

  @override
  Stream<List<int>> readPart(String id) async* {
    final bytes = _parts[id]?.toBytes() ?? Uint8List(0);
    const chunk = 64 * 1024;
    for (var i = 0; i < bytes.length; i += chunk) {
      yield Uint8List.sublistView(bytes, i, i + chunk > bytes.length ? bytes.length : i + chunk);
    }
  }

  @override
  Future<void> commit(String id) async {
    _files[id] = _parts.remove(id)?.takeBytes() ?? Uint8List(0);
  }

  @override
  Future<void> deletePart(String id) async => _parts.remove(id);

  @override
  Future<void> delete(String id) async {
    _parts.remove(id);
    _files.remove(id);
    _manifest.remove(id);
  }

  @override
  Future<Map<String, String>> readManifest() async => Map.of(_manifest);

  @override
  Future<void> recordInManifest(String id, String sha256) async => _manifest[id] = sha256;

  @override
  Future<bool> hasFile(String id) async => _files.containsKey(id);

  @override
  Future<Uint8List> readFile(String id) async => _files[id] ?? (throw StateError('missing'));

  @override
  Future<String?> pathOf(String id) async => null;
}

class _MemorySink implements PartSink {
  final BytesBuilder _builder;
  _MemorySink(this._builder);
  @override
  Future<void> add(List<int> bytes) async => _builder.add(bytes);
  @override
  Future<void> close() async {}
}
