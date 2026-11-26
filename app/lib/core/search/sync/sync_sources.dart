// The synced collections of Release 1, mapped from repository models to index documents (design A9, Requirement
// 33.1): the user's own Session_Observations, Session_Summaries and Companion_Tool results, and the deletion
// tombstones that remove them.
import 'dart:convert';

import 'package:dwino_ai/core/data/converters/timestamp_converters.dart';
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/index_source_repository.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';

/// Index document ids. One prefix per source collection keeps them unique across collections.
String sessionDocId(String id) => 'sessions/$id';
String summaryDocId(String id) => 'sessionSummaries/$id';
String companionDocId(String id) => 'companionResults/$id';

/// Keys of a stored True_False_Game round that hold enum names (round kind, question type, outcome), not text a
/// Student reads. Questions, options, answers and explanations are indexed.
const Set<String> _gameLabelKeys = {'mode', 'type', 'outcome'};

/// The text of a Companion_Tool result: every string of its JSON output, in order (summary, translation, quiz
/// questions, options and explanations, game claims and explanations), never the keys. For a game round the enum
/// labels are left out. Output that is not JSON is used as it is.
String plainTextOf(String output, {Set<String> skipKeys = const {}}) {
  try {
    final out = <String>[];
    void walk(Object? node) {
      switch (node) {
        case String s when s.trim().isNotEmpty:
          out.add(s.trim());
        case List<Object?> l:
          l.forEach(walk);
        case Map<String, Object?> m:
          for (final e in m.entries) {
            if (!skipKeys.contains(e.key)) {
              walk(e.value);
            }
          }
        default:
      }
    }

    walk(jsonDecode(output));
    return out.join('\n');
  } on FormatException {
    return output;
  }
}

SyncChange? sessionChange(Versioned<TutorSession> item) {
  switch (item) {
    case Forward<TutorSession>(:final raw):
      // Written by a newer app: not readable, but the checkpoint still moves past it.
      final at = const ServerTimestampConverter().fromJson(raw['updatedAt']);
      return at == null ? null : SyncChange(updatedAt: at);
    case Current<TutorSession>(:final value):
      final at = value.updatedAt;
      // A local write whose server time is not known yet is skipped.
      if (at == null) return null;
      final text = value.observation.trim();
      final id = sessionDocId(value.id);
      if (text.isEmpty) return SyncChange(updatedAt: at, remove: [id]);
      return SyncChange(
        updatedAt: at,
        upsert: IndexDocument(
          docId: id,
          kind: IndexKind.observation,
          workspaceId: value.workspaceId,
          ownerId: value.ownerId,
          date: at,
          updatedAt: at,
          text: text,
        ),
      );
  }
}

SyncChange? summaryChange(SessionSummary s) {
  final at = s.updatedAt;
  if (at == null) return null;
  final text = [s.text, ...s.highlights].where((t) => t.trim().isNotEmpty).join('\n');
  final id = summaryDocId(s.id);
  if (text.trim().isEmpty) return SyncChange(updatedAt: at, remove: [id]);
  return SyncChange(
    updatedAt: at,
    upsert: IndexDocument(
      docId: id,
      kind: IndexKind.summary,
      workspaceId: s.workspaceId,
      ownerId: s.ownerId,
      date: s.createdAt ?? at,
      updatedAt: at,
      text: text,
    ),
  );
}

SyncChange? companionChange(String uid, CompanionResult r) {
  final at = r.updatedAt;
  if (at == null) return null;
  final text = [
    r.input,
    plainTextOf(r.output, skipKeys: r.tool == CompanionTool.game ? _gameLabelKeys : const {}),
  ].where((t) => t.trim().isNotEmpty).join('\n');
  final id = companionDocId(r.id);
  if (text.trim().isEmpty) return SyncChange(updatedAt: at, remove: [id]);
  return SyncChange(
    updatedAt: at,
    upsert: IndexDocument(
      docId: id,
      kind: IndexKind.companion,
      workspaceId: r.workspaceId,
      ownerId: uid,
      date: r.createdAt ?? at,
      updatedAt: at,
      text: text,
    ),
  );
}

/// A deleted session also takes its summary out of the index.
SyncChange? tombstoneChange(Tombstone t) {
  final at = t.updatedAt;
  if (at == null) return null;
  return SyncChange(
    updatedAt: at,
    remove: switch (t.collection) {
      'sessions' => [sessionDocId(t.docId), summaryDocId(t.docId)],
      'sessionSummaries' => [summaryDocId(t.docId)],
      'companionResults' => [companionDocId(t.docId)],
      _ => const [],
    },
  );
}

List<SyncChange> _present(Iterable<SyncChange?> changes) => [for (final c in changes) ?c];

/// The sources of one user, documents first and tombstones last.
List<SyncSource> userSyncSources(String uid, IndexSourceRepository repo) => [
  _Source<Versioned<TutorSession>>(
    'sessions',
    (after, limit) => repo.sessionsChangedSince(uid, after, limit: limit),
    (after) => repo.watchSessionsChangedSince(uid, after),
    sessionChange,
  ),
  _Source<SessionSummary>(
    'sessionSummaries',
    (after, limit) => repo.summariesChangedSince(uid, after, limit: limit),
    (after) => repo.watchSummariesChangedSince(uid, after),
    summaryChange,
  ),
  _Source<CompanionResult>(
    'companionResults',
    (after, limit) => repo.companionResultsChangedSince(uid, after, limit: limit),
    (after) => repo.watchCompanionResultsChangedSince(uid, after),
    (r) => companionChange(uid, r),
  ),
  _Source<Tombstone>(
    'tombstones',
    (after, limit) => repo.tombstonesChangedSince(uid, after, limit: limit),
    (after) => repo.watchTombstonesChangedSince(uid, after),
    tombstoneChange,
  ),
];

class _Source<T> implements SyncSource {
  @override
  final String key;
  final Future<List<T>> Function(DateTime after, int limit) _fetch;
  final Stream<List<T>> Function(DateTime after) _watch;
  final SyncChange? Function(T item) _map;

  _Source(this.key, this._fetch, this._watch, this._map);

  @override
  Future<List<SyncChange>> fetch(DateTime after, int limit) async => _present((await _fetch(after, limit)).map(_map));

  @override
  Stream<List<SyncChange>> watch(DateTime after) => _watch(after).map((items) => _present(items.map(_map)));
}
