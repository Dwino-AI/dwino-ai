// The per-turn spool that a lower quality tier re-encodes from (design: spool for quality-ladder re-encode).
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/frame_scaler.dart';
import 'package:dwino_ai/features/tutor/capture/png_codec.dart';

/// One step of a turn: the board frame and exactly one second of PCM.
typedef SpoolStep = ({Uint8List rgba, Uint8List pcm});

/// Keeps the steps of one turn, compressed, until the turn is sent or abandoned. Frames are PNG; audio is raw.
abstract interface class TurnSpool {
  int get steps;

  Future<void> add(Uint8List rgba, int width, int height, Uint8List pcmSecond);

  /// The steps in order, decoded one at a time and downscaled to [width]×[height] when that is smaller.
  Stream<SpoolStep> read({required int width, required int height});

  /// Deletes everything. Safe to call twice.
  Future<void> dispose();
}

/// In memory, for the web (bounded by the maximum turn length: about 45 compressed board frames).
class MemoryTurnSpool implements TurnSpool {
  final List<Uint8List> _frames = [];
  final List<Uint8List> _audio = [];

  @override
  int get steps => _frames.length;

  @override
  Future<void> add(Uint8List rgba, int width, int height, Uint8List pcmSecond) async {
    _frames.add(SpoolPng.encode(rgba, width, height));
    _audio.add(Uint8List.fromList(pcmSecond));
  }

  @override
  Stream<SpoolStep> read({required int width, required int height}) async* {
    for (var i = 0; i < _frames.length; i++) {
      yield (rgba: decodeSpoolFrame(_frames[i], width, height), pcm: _audio[i]);
      await Future<void>.delayed(Duration.zero); // let the UI run between frames where there are no isolates
    }
  }

  @override
  Future<void> dispose() async {
    _frames.clear();
    _audio.clear();
  }
}

/// Decodes a spooled frame and downscales it to [width]×[height] when that is smaller.
Uint8List decodeSpoolFrame(Uint8List png, int width, int height) {
  final frame = SpoolPng.decode(png);
  if (frame == null) throw StateError('spool_corrupt');
  if (frame.width == width && frame.height == height) return frame.rgba;
  return FrameScaler.downscale(frame.rgba, frame.width, frame.height, width, height);
}
