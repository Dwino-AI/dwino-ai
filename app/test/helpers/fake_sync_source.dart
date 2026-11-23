import 'dart:async';

import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';

/// An in-memory collection read like Firestore: changes after a timestamp, oldest first.
class FakeSyncSource implements SyncSource {
  @override
  final String key;
  final List<SyncChange> changes = [];
  int fetches = 0;
  Object? failNextFetch;
  final StreamController<List<SyncChange>> live = StreamController.broadcast(sync: true);

  FakeSyncSource(this.key);

  void add(SyncChange c) {
    changes.add(c);
    changes.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
  }

  @override
  Future<List<SyncChange>> fetch(DateTime after, int limit) async {
    fetches++;
    final error = failNextFetch;
    if (error != null) {
      failNextFetch = null;
      throw error;
    }
    return [
      for (final c in changes)
        if (c.updatedAt.isAfter(after)) c,
    ].take(limit).toList();
  }

  @override
  Stream<List<SyncChange>> watch(DateTime after) => live.stream;
}

IndexDocument fakeDoc(String id, String text, {String workspace = 'p-u1', int minute = 0}) => IndexDocument(
  docId: id,
  kind: IndexKind.observation,
  workspaceId: workspace,
  ownerId: 'u1',
  date: DateTime.utc(2026, 1, 1, 0, minute),
  updatedAt: DateTime.utc(2026, 1, 1, 0, minute),
  text: text,
);

SyncChange fakeChange(String id, String text, {String workspace = 'p-u1', int minute = 0}) => SyncChange(
  updatedAt: DateTime.utc(2026, 1, 1, 0, minute),
  upsert: fakeDoc(id, text, workspace: workspace, minute: minute),
);
