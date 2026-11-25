// How a stored turn video (MP4 bytes) is handed to `video_player`, which can only play an asset, a file or a URL.
import 'dart:typed_data';

import 'package:dwino_ai/features/session/history/turn_video_source_stub.dart'
    if (dart.library.io) 'package:dwino_ai/features/session/history/turn_video_source_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/features/session/history/turn_video_source_web.dart'
    as platform;
import 'package:video_player/video_player.dart';

/// A player controller (not initialised yet) and what to clean up once it is disposed.
class TurnVideoSource {
  final VideoPlayerController controller;
  final Future<void> Function() _release;
  TurnVideoSource(this.controller, this._release);

  Future<void> dispose() async {
    await controller.dispose();
    await _release();
  }
}

/// [key] names the video (session and turn), so a native temporary file is not written twice.
Future<TurnVideoSource> openTurnVideo(Uint8List bytes, String key) => platform.openTurnVideo(bytes, key);
