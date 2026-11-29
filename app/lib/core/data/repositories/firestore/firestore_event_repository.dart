import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/converters/blob_splitter.dart';
import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_cursor.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

class FirestoreEventRepository implements EventRepository {
  final FirestoreRefs _refs;
  FirestoreEventRepository(this._refs);

  @override
  Future<void> appendBatch({required String sessionId, required List<SessionEvent> events, int? checkpointSeq}) async {
    if (events.isEmpty) return;
    final seqs = {for (final e in events) e.seq};
    if (seqs.length > EventRepository.maxSeqAdvance) {
      throw ArgumentError.value(events.length, 'events', 'a batch may advance at most 20 sequence numbers');
    }
    for (final e in events) {
      if (e.id != e.expectedId) {
        throw ArgumentError.value(e.id, 'events', 'id must be ${e.expectedId} for seq ${e.seq}');
      }
    }
    final collection = _refs.events(sessionId);
    final batch = _refs.db.batch();
    for (final e in events) {
      batch.set(collection.doc(e.id), e);
    }
    batch.update(_refs.db.doc('sessions/$sessionId'), {
      'lastSeq': seqs.reduce((a, b) => a > b ? a : b),
      'checkpointSeq': ?checkpointSeq,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  @override
  Future<Page<SessionEvent>> metadataPage(String sessionId, {PageCursor? after, int? limit, int? fromSeq}) {
    var query = _refs.events(sessionId).where('heavy', isEqualTo: false);
    if (fromSeq != null) query = query.where('seq', isGreaterThanOrEqualTo: fromSeq);
    return readPage(query.orderBy('seq'), after: after, limit: limit, map: (d) => d.data());
  }

  @override
  Future<List<SessionEvent>> lastStudentTurns(String sessionId, int count) async {
    final snapshot = await _refs
        .events(sessionId)
        .where('heavy', isEqualTo: false)
        .where('kind', isEqualTo: 'student_turn')
        .orderBy('seq', descending: true)
        .limit(count.clamp(1, kMaxPageSize))
        .get();
    return [for (final d in snapshot.docs) d.data()];
  }

  @override
  Future<List<SessionEvent>> conversationEvents(String sessionId, {int afterSeq = 0}) async {
    final out = <SessionEvent>[];
    for (final kind in const ['student_turn', 'tutor_reply']) {
      var query = _refs.events(sessionId).where('heavy', isEqualTo: false).where('kind', isEqualTo: kind);
      if (afterSeq > 0) query = query.where('seq', isGreaterThan: afterSeq);
      // Newest first, which the declared (heavy, kind, seq descending) index serves; the result is sorted again.
      final ordered = query.orderBy('seq', descending: true);
      PageCursor? cursor;
      var read = 0;
      do {
        final page = await readPage(ordered, after: cursor, limit: kMaxPageSize, map: (d) => d.data());
        out.addAll(page.items);
        read += page.items.length;
        cursor = page.next;
      } while (cursor != null && read < EventRepository.maxConversationEvents);
    }
    out.sort((a, b) => a.seq.compareTo(b.seq));
    return out;
  }

  @override
  Future<Uint8List?> loadHeavy(String sessionId, int seq, {bool cacheFirst = false}) async {
    final events = _refs.events(sessionId);
    Future<SessionEvent?> read(String id) async {
      if (cacheFirst) {
        try {
          final cached = (await events.doc(id).get(const GetOptions(source: Source.cache))).data();
          if (cached != null) return cached;
        } on FirebaseException {
          // Not in the local copy: ask the server.
        }
      }
      return (await events.doc(id).get()).data();
    }

    final first = await read(EventId.heavy(seq, 0));
    if (first == null) return null;
    Uint8List bytesOf(SessionEvent e) => switch (e.payload) {
      TurnVideoPayload(:final video) => video,
      BoardCheckpointPayload(:final data) => data,
      _ => Uint8List(0),
    };
    final total = switch (first.payload) {
      TurnVideoPayload(:final parts) || BoardCheckpointPayload(:final parts) => parts,
      _ => 1,
    };
    final parts = <Uint8List>[bytesOf(first)];
    for (var part = 1; part < total; part++) {
      final next = await read(EventId.heavy(seq, part));
      if (next == null) return null; // an incomplete payload is treated as missing
      parts.add(bytesOf(next));
    }
    return BlobSplitter.join(parts);
  }

  @override
  Future<int> highestSeq(String sessionId) async {
    final snapshot = await _refs.events(sessionId).orderBy('seq', descending: true).limit(1).get();
    return snapshot.docs.isEmpty ? 0 : snapshot.docs.first.data().seq;
  }

  @override
  Future<void> updateTranscript(String sessionId, int seq, {String? transcript, required TranscriptStatus status}) =>
      // The rules allow only these two fields to change on a Student_Turn event.
      _refs.db.doc('sessions/$sessionId/events/${EventId.meta(seq)}').update({
        'transcript': ?transcript,
        'transcriptStatus': wireName(status),
      });
}
