import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/blob_splitter.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

class _Cursor implements PageCursor {
  final int index;
  const _Cursor(this.index);
}

/// In-memory events with the same create-only and paging behaviour as the Firestore implementation.
class FakeEventRepository implements EventRepository {
  final Map<String, SessionEvent> docs = {};
  int checkpointSeq = 0;
  int lastSeq = 0;
  int batches = 0;

  /// Fails the next appendBatch calls with this error while non-empty.
  final List<Object> failures = [];

  /// Offline: writes land in the local documents but the server never acknowledges them.
  bool offline = false;

  List<SessionEvent> get sorted => docs.values.toList()..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<void> appendBatch({required String sessionId, required List<SessionEvent> events, int? checkpointSeq}) async {
    if (failures.isNotEmpty) throw failures.removeAt(0);
    for (final e in events) {
      final existing = docs[e.id];
      if (existing != null && existing.toJson().toString() != e.toJson().toString()) throw SeqConflictException(e.seq);
    }
    for (final e in events) {
      docs[e.id] = e;
      if (e.seq > lastSeq) lastSeq = e.seq;
    }
    if (checkpointSeq != null) this.checkpointSeq = checkpointSeq;
    batches++;
    if (offline) await Completer<void>().future;
  }

  @override
  Future<Page<SessionEvent>> metadataPage(String sessionId, {PageCursor? after, int? limit, int? fromSeq}) async {
    final all = [
      for (final e in sorted)
        if (!e.isHeavy && (fromSeq == null || e.seq >= fromSeq)) e,
    ];
    final start = after is _Cursor ? after.index : 0;
    final size = clampPageSize(limit);
    final items = all.skip(start).take(size).toList();
    final hasMore = start + size < all.length;
    return Page(items: items, next: hasMore ? _Cursor(start + size) : null);
  }

  @override
  Future<List<SessionEvent>> lastStudentTurns(String sessionId, int count) async => [
    for (final e in sorted.reversed)
      if (e.payload is StudentTurnPayload) e,
  ].take(count).toList();

  @override
  Future<List<SessionEvent>> conversationEvents(String sessionId, {int afterSeq = 0}) async => [
    for (final e in sorted)
      if (e.seq > afterSeq && (e.payload is StudentTurnPayload || e.payload is TutorReplyPayload)) e,
  ]..sort((a, b) => a.seq.compareTo(b.seq));

  @override
  Future<Uint8List?> loadHeavy(String sessionId, int seq, {bool cacheFirst = false}) async {
    final parts = <Uint8List>[];
    for (var p = 0; ; p++) {
      final e = docs['${seq.toString().padLeft(10, '0')}-${p.toString().padLeft(2, '0')}'];
      if (e == null) return p == 0 ? null : BlobSplitter.join(parts);
      parts.add(switch (e.payload) {
        BoardCheckpointPayload(:final data) => data,
        TurnVideoPayload(:final video) => video,
        _ => Uint8List(0),
      });
    }
  }

  @override
  Future<int> highestSeq(String sessionId) async => docs.values.fold<int>(0, (m, e) => e.seq > m ? e.seq : m);

  @override
  Future<void> updateTranscript(
    String sessionId,
    int seq, {
    String? transcript,
    required TranscriptStatus status,
  }) async {}
}
