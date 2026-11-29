// The two required voice models (Voice Activity Detector and Turn Detector) shown as one "Speech helpers" item: one
// size, one progress. Pure Dart.
import 'package:dwino_ai/core/capability/capability_providers.dart' show kFeatureModelFiles;
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';

/// The file ids that make up the Speech helpers.
final Set<String> kSpeechHelperIds = {kFeatureModelFiles[Feature.vad]!, kFeatureModelFiles[Feature.turnDetector]!};

/// The one state of the helper files [specs]: the worst status wins (failed, then downloading, then verifying), it is
/// ready only when every file is, and bytes and speed add up over all files.
FileState combineFileStates(List<ModelSpec> specs, Map<String, FileState> states) {
  final total = specs.fold<int>(0, (sum, s) => sum + s.sizeBytes);
  var received = 0;
  double? speed;
  for (final s in specs) {
    final f = states[s.id];
    if (f?.status == FileStatus.ready) {
      received += s.sizeBytes;
    } else if (f != null) {
      received += f.received.clamp(0, s.sizeBytes);
      final v = f.status == FileStatus.downloading ? f.bytesPerSecond : null;
      if (v != null) speed = (speed ?? 0) + v;
    }
  }
  FileStatus status(Iterable<FileStatus> all) {
    if (all.any((x) => x == FileStatus.failed || x == FileStatus.corrupt)) return FileStatus.failed;
    if (all.any((x) => x == FileStatus.downloading)) return FileStatus.downloading;
    if (all.any((x) => x == FileStatus.verifying)) return FileStatus.verifying;
    if (all.every((x) => x == FileStatus.ready)) return FileStatus.ready;
    return FileStatus.missing;
  }

  final combined = status([for (final s in specs) states[s.id]?.status ?? FileStatus.missing]);
  final firstError = [for (final s in specs) states[s.id]?.errorCode].whereType<String>().firstOrNull;
  return FileState(
    combined,
    received: received,
    total: total,
    bytesPerSecond: speed,
    errorCode: combined == FileStatus.failed ? firstError : null,
  );
}
