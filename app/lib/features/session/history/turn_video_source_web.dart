import 'dart:js_interop';
import 'dart:typed_data';

import 'package:dwino_ai/features/session/history/turn_video_source.dart';
import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

/// Web: the bytes become a Blob behind an object URL, revoked when the player closes. Unlike a `data:` URL there is
/// no base64 copy of the video and no URL length limit.
Future<TurnVideoSource> openTurnVideo(Uint8List bytes, String key) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'video/mp4'));
  final url = web.URL.createObjectURL(blob);
  return TurnVideoSource(VideoPlayerController.networkUrl(Uri.parse(url)), () async => web.URL.revokeObjectURL(url));
}
