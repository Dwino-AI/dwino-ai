// Rebuilds the board of a stored session: newest checkpoint plus the `board_ops` events after it (Requirement 18.5).
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/features/tutor/board/checkpoint_codec.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';

abstract final class BoardResume {
  /// Loads the board. A missing or unreadable checkpoint falls back to applying every stored op from the start;
  /// an op that does not decode is skipped. Never throws for stored data problems.
  static Future<BoardSnapshot> load(
    EventRepository events,
    String sessionId, {
    required int checkpointSeq,
    Future<BoardSnapshot?> Function(Uint8List bytes) decode = CheckpointCodec.decode,
  }) async {
    var snapshot = const BoardSnapshot(BoardState.empty(), StoredViewport.initial);
    var fromSeq = 1;
    if (checkpointSeq > 0) {
      try {
        final bytes = await events.loadHeavy(sessionId, checkpointSeq);
        final decoded = bytes == null ? null : await decode(bytes);
        if (decoded != null) {
          snapshot = decoded;
          fromSeq = checkpointSeq + 1;
        }
      } on Object {
        // fall through: replay from the first op
      }
    }
    var state = snapshot.state;
    PageCursor? cursor;
    do {
      final page = await events.metadataPage(sessionId, after: cursor, limit: kMaxPageSize, fromSeq: fromSeq);
      for (final event in page.items) {
        final payload = event.payload;
        if (payload is! BoardOpsPayload) continue;
        for (final json in payload.ops) {
          final op = BoardOp.fromJson(json);
          if (op != null) state = state.apply(op);
        }
      }
      cursor = page.next;
    } while (cursor != null);
    return BoardSnapshot(state, snapshot.viewport);
  }
}
