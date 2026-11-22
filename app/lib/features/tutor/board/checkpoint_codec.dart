// The `board_checkpoint` payload: zlib-compressed JSON of the full board with registry and viewport
// (Requirement 20.7, Property 6). Pure Dart apart from the isolate hop.
import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// The camera as stored with a checkpoint.
final class StoredViewport {
  final double zoom;
  final Pt center;
  const StoredViewport(this.zoom, this.center);

  static const StoredViewport initial = StoredViewport(1, Pt(BoardSpec.width / 2, BoardSpec.height / 2));

  @override
  bool operator ==(Object other) => other is StoredViewport && other.zoom == zoom && other.center == center;

  @override
  int get hashCode => Object.hash(zoom, center);
}

/// A restored board and camera.
final class BoardSnapshot {
  final BoardState state;
  final StoredViewport viewport;
  const BoardSnapshot(this.state, this.viewport);
}

abstract final class CheckpointCodec {
  /// Elements encoded between two yields to the event loop where isolates are unavailable (web).
  static const int yieldEvery = 200;

  /// Compresses [state] and [viewport]. Runs in a background isolate on native platforms. On web, where there
  /// are no isolates, encoding is chunked and yields to the event loop between chunks.
  static Future<Uint8List> encode(BoardState state, StoredViewport viewport) {
    if (kIsWeb) return _encodeChunked(state, viewport);
    return Isolate.run(() => encodeSync(state, viewport));
  }

  /// Decodes a checkpoint, or null when the bytes are not a readable checkpoint.
  static Future<BoardSnapshot?> decode(Uint8List bytes) {
    if (kIsWeb) return Future.value(decodeSync(bytes));
    return Isolate.run(() => decodeSync(bytes));
  }

  static Uint8List encodeSync(BoardState state, StoredViewport viewport) =>
      _deflate(jsonEncode(_json(state, viewport)));

  static Map<String, Object?> _json(BoardState state, StoredViewport viewport) => {
    ...state.toJson(),
    'viewport': [viewport.zoom, viewport.center.x, viewport.center.y],
  };

  static Future<Uint8List> _encodeChunked(BoardState state, StoredViewport viewport) async {
    final head = state.toJson()..remove('elements');
    final out = StringBuffer('{"v":${jsonEncode(head['v'])},"revision":${jsonEncode(head['revision'])},')
      ..write('"registry":${jsonEncode(head['registry'])},')
      ..write('"viewport":${jsonEncode([viewport.zoom, viewport.center.x, viewport.center.y])},"elements":[');
    var i = 0;
    for (final e in state.elements) {
      if (i > 0) out.write(',');
      out.write(jsonEncode(e.toJson()));
      if (++i % yieldEvery == 0) await Future<void>.delayed(Duration.zero);
    }
    out.write(']}');
    return _deflate(out.toString());
  }

  static BoardSnapshot? decodeSync(Uint8List bytes) {
    try {
      final text = utf8.decode(const ZLibDecoder().decodeBytes(bytes));
      final json = jsonDecode(text);
      final state = BoardState.fromJson(json);
      if (state == null) return null;
      var viewport = StoredViewport.initial;
      final v = (json as Map)['viewport'];
      if (v is List && v.length == 3) {
        final zoom = (v[0] as num).toDouble();
        final c = BoardGeometry.clampPoint(Pt((v[1] as num).toDouble(), (v[2] as num).toDouble()));
        if (zoom.isFinite && c != null) viewport = StoredViewport(zoom, c);
      }
      return BoardSnapshot(state, viewport);
    } on Object {
      return null;
    }
  }

  static Uint8List _deflate(String json) => Uint8List.fromList(const ZLibEncoder().encodeBytes(utf8.encode(json)));
}
