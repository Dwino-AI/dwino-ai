import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/features/session/history/turn_video_source.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

/// Android, iOS and macOS: the bytes go to a temporary file, deleted when the player closes.
Future<TurnVideoSource> openTurnVideo(Uint8List bytes, String key) async {
  final dir = await getTemporaryDirectory();
  final safe = key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final file = File('${dir.path}/turn_video_$safe.mp4');
  if (!await file.exists() || await file.length() != bytes.length) await file.writeAsBytes(bytes, flush: true);
  return TurnVideoSource(VideoPlayerController.file(file), () async {
    try {
      await file.delete();
    } on FileSystemException {
      // Already gone, or still open on a platform that locks it: the OS clears temporary files.
    }
  });
}
