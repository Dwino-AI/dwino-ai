// Storage of the Model_Pack files (Requirement 30.8, design "Model provisioning"). Pure Dart interfaces.
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dwino_ai/core/models/model_downloader.dart' show CancelToken;
import 'package:dwino_ai/core/models/model_handle.dart';

/// Append-only writer of a partial file.
abstract interface class PartSink {
  /// Completes when the chunk is accepted; the downloader waits for it, which applies back-pressure.
  Future<void> add(List<int> bytes);
  Future<void> close();
}

/// Where model files live. Native: the application support directory. Web: Origin Private File System, with Cache
/// Storage when OPFS throws ([FallbackModelFileStore]). There is no in-memory store in the app.
///
/// A file is `ready` only when the final file exists and the manifest names the checksum that Remote_Config lists
/// now. The manifest is written after the file, so a half-written set is never used, and a model replaced in
/// Remote_Config downloads again.
abstract interface class ModelFileStore {
  /// False when files vanish with the page or the process. Only the in-memory test double reports false.
  bool get persistent;

  /// Bytes in the `.part` file of [id], or 0.
  Future<int> partialLength(String id);

  /// Opens the `.part` file. [append] false starts it from zero.
  Future<PartSink> openPart(String id, {required bool append});

  /// The `.part` content in chunks, for the streaming checksum.
  Stream<List<int>> readPart(String id);

  /// SHA-256 (lowercase hex) of the `.part` file. [onProgress] gets the bytes verified so far. The store hashes
  /// because only it holds the platform file.
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel});

  /// Replaces the final file with the `.part` file. Moves, never copies, where the platform can.
  Future<void> commit(String id);

  Future<void> deletePart(String id);

  /// Deletes the final file, its `.part` file and its manifest entry.
  Future<void> delete(String id);

  /// The checksum recorded for each stored final file.
  Future<Map<String, String>> readManifest();

  /// Records [sha256] for [id]. Called after [commit].
  Future<void> recordInManifest(String id, String sha256);

  Future<bool> hasFile(String id);

  /// A revocable `blob:` URL for the final file (web); null where the platform has a path. `delete` revokes the
  /// outstanding handles of the id first.
  Future<ModelHandle?> openUrl(String id);

  /// A file system path for native sessions; null where there is none (web).
  Future<String?> pathOf(String id);
}

/// Free storage in bytes, or null when the platform cannot tell (the check is then skipped).
abstract interface class FreeSpaceProbe {
  Future<int?> freeBytes();
}

/// In-memory store: the test double (and the placeholder on platforms that have no file storage).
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

  /// Test helper: the whole final file.
  Future<Uint8List> readFile(String id) async => _files[id] ?? (throw StateError('missing'));

  @override
  Future<ModelHandle?> openUrl(String id) async => null;

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) =>
      sha256OfChunks(readPart(id), onProgress: onProgress, cancel: cancel);

  @override
  Future<String?> pathOf(String id) async => null;
}

/// Writes to [primary] (OPFS on web) and, when a call on it throws, to [secondary] (Cache Storage). Reads look in
/// [primary], then in [secondary]. The choice is made by catching the failure at the point of use, with no probe.
/// When both fail the error reaches the caller (the download card shows it with its retry).
class FallbackModelFileStore implements ModelFileStore {
  FallbackModelFileStore(this.primary, this.secondary);

  final ModelFileStore primary;
  final ModelFileStore secondary;

  @override
  bool get persistent => true;

  static Future<T?> _tryRead<T>(Future<T> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _partInPrimary(String id) async => ((await _tryRead(() => primary.partialLength(id))) ?? 0) > 0;

  @override
  Future<int> partialLength(String id) async {
    final fromPrimary = (await _tryRead(() => primary.partialLength(id))) ?? 0;
    return fromPrimary > 0 ? fromPrimary : secondary.partialLength(id);
  }

  @override
  Future<PartSink> openPart(String id, {required bool append}) async {
    if (append && !await _partInPrimary(id) && await secondary.partialLength(id) > 0) {
      return secondary.openPart(id, append: true);
    }
    try {
      final sink = await primary.openPart(id, append: append);
      // A fresh start must not leave an older part behind in the other store.
      if (!append) await _tryRead(() => secondary.deletePart(id));
      return sink;
    } catch (_) {
      await _tryRead(() => primary.deletePart(id));
      return secondary.openPart(id, append: append && await secondary.partialLength(id) > 0);
    }
  }

  @override
  Stream<List<int>> readPart(String id) async* {
    yield* await _partInPrimary(id) ? primary.readPart(id) : secondary.readPart(id);
  }

  @override
  Future<void> commit(String id) async => await _partInPrimary(id) ? primary.commit(id) : secondary.commit(id);

  @override
  Future<void> deletePart(String id) async {
    await _tryRead(() => primary.deletePart(id));
    await _tryRead(() => secondary.deletePart(id));
  }

  @override
  Future<void> delete(String id) async {
    await _tryRead(() => primary.delete(id));
    await _tryRead(() => secondary.delete(id));
  }

  @override
  Future<Map<String, String>> readManifest() async => {
    ...?await _tryRead(secondary.readManifest),
    ...?await _tryRead(primary.readManifest),
  };

  @override
  Future<void> recordInManifest(String id, String sha256) async => (await _tryRead(() => primary.hasFile(id)) ?? false)
      ? primary.recordInManifest(id, sha256)
      : secondary.recordInManifest(id, sha256);

  @override
  Future<bool> hasFile(String id) async =>
      (await _tryRead(() => primary.hasFile(id)) ?? false) || await secondary.hasFile(id);

  @override
  Future<ModelHandle?> openUrl(String id) async =>
      (await _tryRead(() => primary.hasFile(id)) ?? false) ? primary.openUrl(id) : secondary.openUrl(id);

  @override
  Future<String> sha256OfPart(String id, {void Function(int verified)? onProgress, CancelToken? cancel}) async =>
      await _partInPrimary(id)
      ? primary.sha256OfPart(id, onProgress: onProgress, cancel: cancel)
      : secondary.sha256OfPart(id, onProgress: onProgress, cancel: cancel);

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

/// The hash worker is missing or failed; the download card shows a retry.
class VerifyUnavailable implements Exception {
  final String? detail;
  const VerifyUnavailable([this.detail]);
  @override
  String toString() => 'VerifyUnavailable($detail)';
}

/// SHA-256 over [chunks] without holding the whole file. Throws [StateError] when [cancel] is cancelled.
Future<String> sha256OfChunks(
  Stream<List<int>> chunks, {
  void Function(int verified)? onProgress,
  CancelToken? cancel,
}) async {
  final out = _DigestSink();
  final input = sha256.startChunkedConversion(out);
  var verified = 0;
  await for (final chunk in chunks) {
    if (cancel?.isCancelled ?? false) throw StateError('cancelled');
    input.add(chunk);
    verified += chunk.length;
    onProgress?.call(verified);
  }
  input.close();
  return out.value.toString();
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
