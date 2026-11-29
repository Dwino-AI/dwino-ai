import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

/// Another device wrote the same sequence number first.
class SeqConflictException implements Exception {
  final int seq;
  const SeqConflictException(this.seq);
}

/// Appends and reads Session_Events. Heavy events are read on demand and never listened to.
abstract interface class EventRepository {
  /// At most this many sequence numbers can be advanced in one batch (the rules bound `lastSeq` growth).
  static const int maxSeqAdvance = 20;

  /// Writes [events] (ids derive from the sequence number, so a retry creates no duplicate) and advances `lastSeq`
  /// on the session in the same batch. [checkpointSeq] also moves the checkpoint pointer, in the same batch.
  Future<void> appendBatch({required String sessionId, required List<SessionEvent> events, int? checkpointSeq});

  /// Metadata events (`heavy == false`) ordered by sequence number, at most 50 per page.
  Future<Page<SessionEvent>> metadataPage(String sessionId, {PageCursor? after, int? limit, int? fromSeq});

  /// The newest [count] Student_Turn metadata events, newest first.
  Future<List<SessionEvent>> lastStudentTurns(String sessionId, int count);

  /// The most conversation events [conversationEvents] reads, per kind.
  static const int maxConversationEvents = 2000;

  /// The Student_Turn and Tutor reply metadata events after [afterSeq] (all when it is 0), oldest first, read in pages
  /// of at most 50 and at most [maxConversationEvents] of each kind (the newest ones when there are more). Session_Processing
  /// reads these only, not the board events.
  Future<List<SessionEvent>> conversationEvents(String sessionId, {int afterSeq = 0});

  /// The binary payload of a heavy event (all its parts joined), or null when it does not exist. With [cacheFirst] the
  /// device's own copy is read before the server is asked, which a session that was just open always has.
  Future<Uint8List?> loadHeavy(String sessionId, int seq, {bool cacheFirst = false});

  /// Highest sequence number stored, for a lease takeover. Zero when there are no events.
  Future<int> highestSeq(String sessionId);

  Future<void> updateTranscript(String sessionId, int seq, {String? transcript, required TranscriptStatus status});
}
