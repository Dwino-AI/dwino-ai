// Resumable, verified download of one Model_Pack file (Requirement 30.4 to 30.6, Property 38). Pure Dart.
import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:dwino_ai/core/models/model_store.dart';

/// Server answer to a GET, possibly with a Range header.
class FetchResponse {
  final int status;
  final Stream<List<int>> body;
  const FetchResponse(this.status, this.body);
}

abstract interface class RangeFetcher {
  /// GET [url]; when [start] is not null, sends `Range: bytes=start-`.
  Future<FetchResponse> open(Uri url, {int? start});
}

class CancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// The file as Remote_Config describes it.
class ModelSpec {
  final String id;
  final Uri url;
  final String sha256;
  final int sizeBytes;
  final bool required;
  const ModelSpec({
    required this.id,
    required this.url,
    required this.sha256,
    required this.sizeBytes,
    this.required = true,
  });
}

class DownloadProgress {
  final int received;
  final int total;
  const DownloadProgress(this.received, this.total);
  double get fraction => total == 0 ? 0 : (received / total).clamp(0, 1).toDouble();
}

sealed class DownloadOutcome {
  const DownloadOutcome();
}

/// Verified and recorded in the manifest.
final class DownloadReady extends DownloadOutcome {
  const DownloadReady();
}

/// Stopped by the user. The `.part` file stays so a retry resumes.
final class DownloadCancelled extends DownloadOutcome {
  const DownloadCancelled();
}

/// The checksum did not match. The file was deleted and is never used.
final class DownloadCorrupt extends DownloadOutcome {
  const DownloadCorrupt();
}

/// Network or server failure. [code] is `network`, `http_<status>`, `incomplete` or `size`.
final class DownloadFailed extends DownloadOutcome {
  final String code;
  const DownloadFailed(this.code);
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class ModelDownloader {
  final ModelFileStore store;
  final RangeFetcher fetcher;
  final DateTime Function() now;
  final Duration progressInterval;

  ModelDownloader({
    required this.store,
    required this.fetcher,
    DateTime Function()? now,
    this.progressInterval = const Duration(milliseconds: 100),
  }) : now = now ?? DateTime.now;

  /// Downloads [spec], resuming from the last stored byte when the server answers a Range request with 206 and
  /// starting over when it answers 200. [onVerifying] fires before the checksum starts.
  Future<DownloadOutcome> download(
    ModelSpec spec, {
    CancelToken? cancel,
    void Function(DownloadProgress progress)? onProgress,
    void Function()? onVerifying,
  }) async {
    var stored = await store.partialLength(spec.id);
    if (stored > spec.sizeBytes) {
      await store.deletePart(spec.id);
      stored = 0;
    }
    if (stored < spec.sizeBytes) {
      final outcome = await _transfer(spec, stored, cancel, onProgress);
      if (outcome != null) return outcome;
    }
    if (cancel?.isCancelled ?? false) return const DownloadCancelled();

    final length = await store.partialLength(spec.id);
    if (length != spec.sizeBytes) {
      if (length > spec.sizeBytes) await store.deletePart(spec.id);
      return DownloadFailed(length > spec.sizeBytes ? 'size' : 'incomplete');
    }
    onVerifying?.call();
    final digest = await _checksum(spec.id);
    if (digest != spec.sha256.toLowerCase()) {
      await store.deletePart(spec.id);
      return const DownloadCorrupt();
    }
    await store.commit(spec.id);
    // The manifest is written last, so a half-finished set is never treated as ready.
    await store.recordInManifest(spec.id, digest);
    return const DownloadReady();
  }

  /// Returns null when the bytes are all stored, otherwise the outcome that ends the attempt.
  Future<DownloadOutcome?> _transfer(
    ModelSpec spec,
    int stored,
    CancelToken? cancel,
    void Function(DownloadProgress)? onProgress,
  ) async {
    var start = stored;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (cancel?.isCancelled ?? false) return const DownloadCancelled();
      final FetchResponse response;
      try {
        response = await fetcher.open(spec.url, start: start > 0 ? start : null);
      } catch (_) {
        return const DownloadFailed('network');
      }
      var append = start > 0;
      if (response.status == 416 && start > 0) {
        // The stored bytes do not fit the file on the server: start again from zero.
        await store.deletePart(spec.id);
        start = 0;
        continue;
      }
      if (response.status == 200) {
        append = false; // The server ignored the range, so the body is the whole file.
        start = 0;
      } else if (!(response.status == 206 && start > 0)) {
        return DownloadFailed('http_${response.status}');
      }

      final sink = await store.openPart(spec.id, append: append);
      var received = start;
      var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
      try {
        await for (final chunk in response.body) {
          if (cancel?.isCancelled ?? false) {
            await sink.close();
            return const DownloadCancelled();
          }
          await sink.add(chunk);
          received += chunk.length;
          final t = now();
          if (t.difference(lastReport) >= progressInterval) {
            lastReport = t;
            onProgress?.call(DownloadProgress(received, spec.sizeBytes));
          }
          if (received > spec.sizeBytes) break;
        }
      } catch (_) {
        await sink.close();
        return const DownloadFailed('network');
      }
      await sink.close();
      onProgress?.call(DownloadProgress(received, spec.sizeBytes));
      return null;
    }
    return const DownloadFailed('http_416');
  }

  /// SHA-256 over the stored part in a streaming loop, never holding the whole file.
  Future<String> _checksum(String id) async {
    final out = _DigestSink();
    final input = sha256.startChunkedConversion(out);
    await for (final chunk in store.readPart(id)) {
      input.add(chunk);
    }
    input.close();
    return out.value.toString();
  }
}
