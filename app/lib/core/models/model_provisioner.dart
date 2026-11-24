// Download orchestration for the Model_Pack (Requirement 30). Pure Dart.
import 'dart:async';

import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';

enum FileStatus { missing, downloading, verifying, ready, corrupt, failed }

class FileState {
  final FileStatus status;
  final int received;
  final int total;

  /// Smoothed transfer speed in bytes per second, or null before two samples exist.
  final double? bytesPerSecond;

  /// Analytics-safe error code of a failed download.
  final String? errorCode;
  const FileState(this.status, {this.received = 0, this.total = 0, this.bytesPerSecond, this.errorCode});

  double get fraction => total == 0 ? 0 : (received / total).clamp(0, 1).toDouble();

  Duration? get remaining {
    final speed = bytesPerSecond;
    if (speed == null || speed <= 0 || status != FileStatus.downloading) return null;
    return Duration(seconds: ((total - received) / speed).ceil());
  }
}

/// What must happen before a download may start.
sealed class Preflight {
  const Preflight();
}

final class PreflightOk extends Preflight {
  const PreflightOk();
}

/// Less free storage than the download size plus the safety margin. The screen shows [requiredBytes] and starts
/// nothing (Requirement 30.10).
final class PreflightInsufficientSpace extends Preflight {
  final int requiredBytes;
  final int freeBytes;
  const PreflightInsufficientSpace(this.requiredBytes, this.freeBytes);
}

/// A metered mobile connection: the user confirms first (Requirement 30.9).
final class PreflightConfirmMetered extends Preflight {
  final int downloadBytes;
  const PreflightConfirmMetered(this.downloadBytes);
}

/// Everything else is already stored.
final class PreflightNothingToDo extends Preflight {
  const PreflightNothingToDo();
}

class ModelProvisioner {
  /// Free space that must remain after the download (Requirement 30.10).
  static const int spaceMarginBytes = 100 * 1024 * 1024;

  final ModelFileStore store;
  final RangeFetcher fetcher;
  final FreeSpaceProbe space;
  final void Function(AnalyticsEvent event)? onEvent;
  final DateTime Function() now;

  ModelProvisioner({
    required this.store,
    required this.fetcher,
    required this.space,
    this.onEvent,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final Map<String, FileState> _states = {};
  final StreamController<Map<String, FileState>> _changes = StreamController.broadcast();
  CancelToken? _running;

  Map<String, FileState> get states => Map.unmodifiable(_states);
  Stream<Map<String, FileState>> get changes => _changes.stream;
  bool get busy => _running != null;

  void _set(String id, FileState state) {
    _states[id] = state;
    if (!_changes.isClosed) _changes.add(states);
  }

  /// Recomputes every file state from the store. A file is ready only when its manifest checksum equals the one in
  /// [specs], so a model replaced in Remote_Config shows as missing until it is downloaded again.
  Future<void> refresh(List<ModelSpec> specs) async {
    final manifest = await store.readManifest();
    for (final spec in specs) {
      if (_states[spec.id]?.status == FileStatus.downloading || _states[spec.id]?.status == FileStatus.verifying) {
        continue;
      }
      final ready = manifest[spec.id]?.toLowerCase() == spec.sha256.toLowerCase() && await store.hasFile(spec.id);
      _set(spec.id, FileState(ready ? FileStatus.ready : FileStatus.missing, total: spec.sizeBytes));
    }
    // Forget states of files that left the manifest of Remote_Config.
    _states.removeWhere((id, _) => !specs.any((s) => s.id == id));
  }

  /// Specs that still need a download, in order.
  List<ModelSpec> pending(List<ModelSpec> specs) => [
    for (final s in specs)
      if (_states[s.id]?.status != FileStatus.ready) s,
  ];

  /// Checks the preconditions without starting anything.
  Future<Preflight> check(
    List<ModelSpec> specs, {
    bool onMeteredConnection = false,
    bool confirmedMetered = false,
  }) async {
    final todo = pending(specs);
    if (todo.isEmpty) return const PreflightNothingToDo();
    var bytes = 0;
    for (final s in todo) {
      bytes += s.sizeBytes - await store.partialLength(s.id);
    }
    final free = await space.freeBytes();
    if (free != null && free < bytes + spaceMarginBytes) {
      return PreflightInsufficientSpace(bytes + spaceMarginBytes, free);
    }
    if (onMeteredConnection && !confirmedMetered) return PreflightConfirmMetered(bytes);
    return const PreflightOk();
  }

  /// Downloads [specs] one after the other when [check] allows it, and returns the check that decided.
  Future<Preflight> start(
    List<ModelSpec> specs, {
    bool onMeteredConnection = false,
    bool confirmedMetered = false,
  }) async {
    if (_running != null) return const PreflightOk();
    final decision = await check(specs, onMeteredConnection: onMeteredConnection, confirmedMetered: confirmedMetered);
    if (decision is! PreflightOk) return decision;
    final token = _running = CancelToken();
    try {
      for (final spec in pending(specs)) {
        if (token.isCancelled) break;
        await _downloadOne(spec, token);
      }
    } finally {
      _running = null;
    }
    return decision;
  }

  /// Stops the running download. The `.part` file stays, so the next start resumes from it.
  void cancel() => _running?.cancel();

  Future<void> _downloadOne(ModelSpec spec, CancelToken token) async {
    final already = await store.partialLength(spec.id);
    onEvent?.call(DownloadEvent(DownloadPhase.start, file: spec.id, sizeBytes: spec.sizeBytes));
    _set(spec.id, FileState(FileStatus.downloading, received: already, total: spec.sizeBytes));

    double? speed;
    var lastBytes = already;
    var lastTime = now();
    final downloader = ModelDownloader(store: store, fetcher: fetcher, now: now);
    final outcome = await downloader.download(
      spec,
      cancel: token,
      onProgress: (p) {
        final t = now();
        final dt = t.difference(lastTime).inMilliseconds;
        if (dt > 0) {
          final instant = (p.received - lastBytes) * 1000 / dt;
          speed = speed == null ? instant : speed! * 0.7 + instant * 0.3;
          lastBytes = p.received;
          lastTime = t;
        }
        _set(spec.id, FileState(FileStatus.downloading, received: p.received, total: p.total, bytesPerSecond: speed));
      },
      onVerifying: () => _set(spec.id, FileState(FileStatus.verifying, received: 0, total: spec.sizeBytes)),
      onVerifyProgress: (v) => _set(spec.id, FileState(FileStatus.verifying, received: v, total: spec.sizeBytes)),
    );
    switch (outcome) {
      case DownloadReady():
        _set(spec.id, FileState(FileStatus.ready, received: spec.sizeBytes, total: spec.sizeBytes));
        onEvent?.call(DownloadEvent(DownloadPhase.complete, file: spec.id, sizeBytes: spec.sizeBytes));
      case DownloadCancelled():
        _set(spec.id, FileState(FileStatus.missing, total: spec.sizeBytes));
      case DownloadCorrupt():
        _set(spec.id, FileState(FileStatus.corrupt, total: spec.sizeBytes, errorCode: 'checksum'));
        onEvent?.call(
          DownloadEvent(DownloadPhase.failed, file: spec.id, sizeBytes: spec.sizeBytes, errorCode: 'checksum'),
        );
      case DownloadFailed(:final code):
        _set(spec.id, FileState(FileStatus.failed, total: spec.sizeBytes, errorCode: code));
        onEvent?.call(DownloadEvent(DownloadPhase.failed, file: spec.id, sizeBytes: spec.sizeBytes, errorCode: code));
    }
  }

  /// Deletes a stored file (Settings). The next start downloads it again.
  Future<void> remove(ModelSpec spec) async {
    await store.delete(spec.id);
    _set(spec.id, FileState(FileStatus.missing, total: spec.sizeBytes));
  }

  void dispose() {
    _running?.cancel();
    _changes.close();
  }
}
