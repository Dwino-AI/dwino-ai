// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/event_repository.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/services/export_json.dart';

/// Builds the data export on the device (Requirement 5.8, 5.9): a zip of JSON files with the User_Profile, consent
/// records, sessions with their observation and metadata events, summaries, memory, companion results and the
/// ledger entries of the Personal_Workspace, read in pages of [pageSize]. Turn_Video files are added only when the
/// user asks for them. Nothing leaves the device until the user shares or downloads the archive.
class FirestoreDataExportService implements DataExportService {
  final FirebaseFirestore _db;
  final EventRepository _events;
  final DateTime Function() _now;
  final int pageSize;

  FirestoreDataExportService({
    required FirebaseFirestore db,
    required EventRepository events,
    DateTime Function()? now,
    this.pageSize = 50,
  }) : _db = db,
       _events = events,
       _now = now ?? DateTime.now;

  static const _server = GetOptions(source: Source.server);

  @override
  Future<ExportArchive> build({
    required String uid,
    required bool includeRecordings,
    void Function(int documents)? onProgress,
  }) async {
    final archive = Archive();
    var documents = 0;
    void add(String name, Object? json) {
      final bytes = utf8.encode(encodeJson(json));
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    void counted(int n) {
      documents += n;
      onProgress?.call(documents);
    }

    final profile = await _db.doc('users/$uid').get(_server);
    add('profile.json', exportDocument(profile.id, profile.data()));
    add('consents.json', await _all('users/$uid/consents', counted));
    add('memory.json', await _all('users/$uid/memory', counted));
    add('companion_results.json', await _all('users/$uid/companionResults', counted));
    add('ledger.json', await _all('workspaces/${Workspace.personalId(uid)}/ledger', counted));
    add('session_summaries.json', await _byOwner('sessionSummaries', uid, counted));
    final sessions = <Map<String, Object?>>[];
    await for (final session in _sessionDocs(uid)) {
      sessions.add(exportDocument(session.id, session.data()));
      counted(1);
      final events = await _metadataEvents(session.id, counted);
      add('sessions/${session.id}/events.json', events);
      if (includeRecordings) {
        for (final seq in await _recordingSeqs(session.id)) {
          final bytes = await _events.loadHeavy(session.id, seq);
          if (bytes != null) {
            archive.addFile(ArchiveFile('recordings/${session.id}/$seq.video', bytes.length, bytes));
            counted(1);
          }
        }
      }
    }
    add('sessions.json', sessions);
    final stamp = _now().toUtc().toIso8601String().substring(0, 10);
    final encoded = ZipEncoder().encode(archive);
    return ExportArchive(fileName: 'dwino-ai-export-$stamp.zip', bytes: Uint8List.fromList(encoded));
  }

  /// Every document of the collection at [path] in pages, ordered by document id (no index needed).
  Future<List<Map<String, Object?>>> _all(String path, void Function(int) counted) async {
    final out = <Map<String, Object?>>[];
    String? lastId;
    while (true) {
      var query = _db.collection(path).orderBy(FieldPath.documentId);
      if (lastId != null) query = query.where(FieldPath.documentId, isGreaterThan: lastId);
      final snapshot = await query.limit(pageSize).get(_server);
      for (final d in snapshot.docs) {
        out.add(exportDocument(d.id, d.data()));
      }
      counted(snapshot.docs.length);
      if (snapshot.docs.length < pageSize) return out;
      lastId = snapshot.docs.last.id;
    }
  }

  Future<List<Map<String, Object?>>> _byOwner(String collection, String uid, void Function(int) counted) async {
    final out = <Map<String, Object?>>[];
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var query = _db.collection(collection).where('ownerId', isEqualTo: uid).orderBy('updatedAt');
      if (last != null) query = query.startAfterDocument(last);
      final snapshot = await query.limit(pageSize).get(_server);
      for (final d in snapshot.docs) {
        out.add(exportDocument(d.id, d.data()));
      }
      counted(snapshot.docs.length);
      if (snapshot.docs.length < pageSize) return out;
      last = snapshot.docs.last;
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _sessionDocs(String uid) async* {
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var query = _db.collection('sessions').where('ownerId', isEqualTo: uid).orderBy('updatedAt');
      if (last != null) query = query.startAfterDocument(last);
      final snapshot = await query.limit(pageSize).get(_server);
      for (final d in snapshot.docs) {
        yield d;
      }
      if (snapshot.docs.length < pageSize) return;
      last = snapshot.docs.last;
    }
  }

  Future<List<Map<String, Object?>>> _metadataEvents(String sessionId, void Function(int) counted) async {
    final out = <Map<String, Object?>>[];
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var query = _db.collection('sessions/$sessionId/events').where('heavy', isEqualTo: false).orderBy('seq');
      if (last != null) query = query.startAfterDocument(last);
      final snapshot = await query.limit(pageSize).get(_server);
      for (final d in snapshot.docs) {
        out.add(exportDocument(d.id, d.data()));
      }
      counted(snapshot.docs.length);
      if (snapshot.docs.length < pageSize) return out;
      last = snapshot.docs.last;
    }
  }

  /// Sequence numbers of the session's Turn_Videos, newest first. The part documents share a sequence number.
  Future<Set<int>> _recordingSeqs(String sessionId) async {
    final seqs = <int>{};
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var query = _db
          .collection('sessions/$sessionId/events')
          .where('heavy', isEqualTo: true)
          .where('kind', isEqualTo: 'turn_video')
          .orderBy('seq', descending: true);
      if (last != null) query = query.startAfterDocument(last);
      final snapshot = await query.limit(pageSize).get(_server);
      for (final d in snapshot.docs) {
        final seq = d.data()['seq'];
        if (seq is int) seqs.add(seq);
      }
      if (snapshot.docs.length < pageSize) return seqs;
      last = snapshot.docs.last;
    }
  }
}
