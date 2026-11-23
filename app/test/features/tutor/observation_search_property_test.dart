import 'dart:io';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/features/tutor/session/observation_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _words = ['alpha', 'beta', 'gamma', 'delta', 'omega'];

class _Cursor implements PageCursor {
  final int next;
  const _Cursor(this.next);
}

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('observation_property_test');
    index = await SqliteRetrievalIndex.open('p22', directory: dir.path);
  });
  tearDownAll(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  // Feature: dwino-ai-platform, Property 22: Observation search filters
  property('Feature: dwino-ai-platform, Property 22: Observation search filters', () {
    final observation = combine3(
      integer(min: 1, max: 20), // day of January 2026
      integer(min: 0, max: 23), // hour
      list(integer(min: 0, max: 4), minLength: 1, maxLength: 3), // words
    );
    final dayRange = combine2(integer(min: 1, max: 20), integer(min: 1, max: 20));
    forAll(
      combine4(
        list(observation, maxLength: 10),
        list(integer(min: 0, max: 4), maxLength: 2), // query words, may be empty
        dayRange,
        combine2(boolean(), boolean()), // whether to use from, to
      ),
      (v) async {
        final (observations, queryWords, range, (useFrom, useTo)) = v;
        await index.clearAll();
        final service = RetrievalService(index: index, semantic: () async => null);
        final sessions = <TutorSession>[];
        final docs = <String, (DateTime, Set<String>)>{};
        for (var i = 0; i < observations.length; i++) {
          final (day, hour, ws) = observations[i];
          final at = DateTime.utc(2026, 1, day, hour, i);
          final words = {for (final w in ws) _words[w]};
          final text = 'doc$i ${words.join(' ')}';
          docs[text] = (at, words);
          sessions.add(
            TutorSession(id: 'd$i', workspaceId: 'p-u1', ownerId: 'u1', title: 't', observation: text, updatedAt: at),
          );
          await service.upsert(
            IndexDocument(
              docId: 'sessions/d$i',
              kind: IndexKind.observation,
              workspaceId: 'p-u1',
              ownerId: 'u1',
              date: at,
              updatedAt: at,
              text: text,
            ),
          );
        }
        sessions.sort((a, b) => b.updatedAt!.compareTo(a.updatedAt!));

        final search = SessionObservationSearch(
          service: () async => service,
          workspaceId: 'p-u1',
          excludeSessionId: 'none',
          listPage: (after) async {
            final start = after is _Cursor ? after.next : 0;
            final items = sessions.skip(start).take(3).toList();
            return Page(
              items: [for (final s in items) Current(s)],
              next: start + 3 < sessions.length ? _Cursor(start + 3) : null,
            );
          },
        );

        final low = range.$1 < range.$2 ? range.$1 : range.$2;
        final high = range.$1 < range.$2 ? range.$2 : range.$1;
        final from = useFrom ? DateTime.utc(2026, 1, low) : null;
        final to = useTo ? DateTime.utc(2026, 1, high) : null;
        final query = queryWords.isEmpty ? null : queryWords.map((w) => _words[w]).join(' ');

        bool inRange(DateTime at) => (from == null || at.day >= from.day) && (to == null || at.day <= to.day);
        bool matches(Set<String> words) => query == null || queryWords.any((w) => words.contains(_words[w]));

        final hits = await search.search(query: query, from: from, to: to);
        final expected = {
          if (query != null || from != null || to != null)
            for (final MapEntry(key: text, value: (at, words)) in docs.entries)
              if (inRange(at) && matches(words)) text,
        };
        // A date range returns only observations within the range; a content query only observations of the index
        // result set; a combined query the intersection. Nothing is missing and nothing extra is returned.
        expect({for (final h in hits) h.text}, expected);
        for (final h in hits) {
          expect(inRange(h.date), isTrue, reason: 'inside the date range');
        }
      },
    );
  });
}
