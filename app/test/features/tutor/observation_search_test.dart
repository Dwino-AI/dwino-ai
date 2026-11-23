import 'dart:io';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/features/tutor/session/observation_search.dart';
import 'package:flutter_test/flutter_test.dart';

class _Cursor implements PageCursor {
  final int next;
  const _Cursor(this.next);
}

TutorSession session(String id, String observation, DateTime at, {String ws = 'p-u1'}) =>
    TutorSession(id: id, workspaceId: ws, ownerId: 'u1', title: id, observation: observation, updatedAt: at);

IndexDocument doc(String id, String text, DateTime at, {String ws = 'p-u1', IndexKind kind = IndexKind.observation}) =>
    IndexDocument(
      docId: 'sessions/$id',
      kind: kind,
      workspaceId: ws,
      ownerId: 'u1',
      date: at,
      updatedAt: at,
      text: text,
    );

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;
  late RetrievalService service;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('observation_search_test');
    index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
    service = RetrievalService(index: index, semantic: () async => null);
  });
  tearDown(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  SessionObservationSearch searcher({List<TutorSession> sessions = const [], String exclude = 'now'}) {
    return SessionObservationSearch(
      service: () async => service,
      workspaceId: 'p-u1',
      excludeSessionId: exclude,
      listPage: (after) async {
        final start = after is _Cursor ? after.next : 0;
        final items = sessions.skip(start).take(2).toList();
        return Page(
          items: [for (final s in items) Current(s)],
          next: start + 2 < sessions.length ? _Cursor(start + 2) : null,
        );
      },
    );
  }

  group('by content', () {
    setUp(() async {
      await service.upsert(doc('a', 'Struggles with fractions and common denominators.', DateTime.utc(2026, 1, 10)));
      await service.upsert(doc('b', 'Strong at geometry. Fractions are fine.', DateTime.utc(2026, 2, 10)));
      await service.upsert(doc('now', 'Fractions again today.', DateTime.utc(2026, 3, 1)));
      await service.upsert(doc('other', 'Fractions in a class.', DateTime.utc(2026, 2, 11), ws: 'w-class'));
      await service.upsert(doc('sum', 'Fractions summary.', DateTime.utc(2026, 2, 12), kind: IndexKind.summary));
    });

    test('returns only observations of the Workspace, never the open session, with the whole text', () async {
      final hits = await searcher().search(query: 'fractions');
      expect(hits.map((h) => h.date), [DateTime.utc(2026, 1, 10), DateTime.utc(2026, 2, 10)]..sort());
      expect(hits.length, 2);
      expect(hits.any((h) => h.text.contains('common denominators')), isTrue);
    });

    test('the date range filters the same query, both days included', () async {
      final hits = await searcher().search(
        query: 'fractions',
        from: DateTime.utc(2026, 2, 10),
        to: DateTime.utc(2026, 2, 10),
      );
      expect(hits.map((h) => h.date), [DateTime.utc(2026, 2, 10)]);
    });

    test('without a service nothing is found', () async {
      final none = SessionObservationSearch(
        service: () async => null,
        listPage: (_) async => const Page(items: []),
        workspaceId: 'p-u1',
        excludeSessionId: 'x',
      );
      expect(await none.search(query: 'fractions'), isEmpty);
    });
  });

  group('by date only', () {
    final sessions = [
      session('now', 'today', DateTime.utc(2026, 3, 1)),
      session('d', 'late February', DateTime.utc(2026, 2, 20, 18)),
      session('c', '', DateTime.utc(2026, 2, 20, 9)),
      session('b', 'early February', DateTime.utc(2026, 2, 3)),
      session('a', 'January', DateTime.utc(2026, 1, 5)),
    ];

    test('scans the newest-first list for updatedAt inside the range and skips blank and the open session', () async {
      final hits = await searcher(sessions: sessions)
          .search(from: DateTime.utc(2026, 2, 1), to: DateTime.utc(2026, 2, 28));
      expect(hits.map((h) => h.text), ['late February', 'early February']);
    });

    test('stops at the first session older than the range', () async {
      var pages = 0;
      final s = SessionObservationSearch(
        service: () async => service,
        workspaceId: 'p-u1',
        excludeSessionId: 'now',
        listPage: (after) async {
          pages++;
          return Page(items: [Current(sessions[3]), Current(sessions[4])], next: const _Cursor(2));
        },
      );
      await s.search(from: DateTime.utc(2026, 2, 1));
      expect(pages, 1);
    });

    test('a search with neither text nor dates returns nothing', () async {
      expect(await searcher(sessions: sessions).search(), isEmpty);
    });
  });
}
