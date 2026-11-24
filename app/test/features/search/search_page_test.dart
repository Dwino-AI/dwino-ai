import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:dwino_ai/core/search/retrieval_index.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/features/search/search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/fake_fetcher.dart';
import '../../helpers/pump_app.dart';

class _Space implements FreeSpaceProbe {
  const _Space();
  @override
  Future<int?> freeBytes() async => null;
}

final _embeddingSpec = ModelSpec(
  id: kEmbeddingModelFileId,
  url: Uri.parse('https://x.test/e'),
  sha256: 'abc',
  sizeBytes: 387710976,
);

class _NoIndex implements RetrievalIndex {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Service extends RetrievalService {
  final SearchResults results;
  SearchFilter? lastFilter;
  _Service(this.results) : super(index: _NoIndex(), semantic: () async => null);

  @override
  Future<SearchResults> search(
    String query, {
    required SearchOrigin origin,
    SearchFilter filter = SearchFilter.none,
    int limit = 10,
  }) async {
    lastFilter = filter;
    return results;
  }
}

SearchHit hit(String id, String text, IndexKind kind, MatchKind match) => SearchHit(
  docId: id,
  chunkIndex: 0,
  text: text,
  kind: kind,
  workspaceId: 'p-u1',
  date: DateTime.utc(2026, 2, 3),
  score: 1,
  match: match,
);

void main() {
  setUpAll(loadAppFonts);

  Future<_Service> pump(
    WidgetTester tester, {
    SemanticStatus status = SemanticStatus.unavailable,
    SearchResults? results,
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final preferences = await SharedPreferences.getInstance();
    final store = MemoryModelFileStore();
    final provisioner = ModelProvisioner(store: store, fetcher: FakeFetcher(bytesOf(16)), space: const _Space());
    addTearDown(provisioner.dispose);
    final service = _Service(results ?? const SearchResults([], MatchKind.keyword));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelPackSpecsProvider.overrideWithValue([_embeddingSpec]),
          modelFileStoreProvider.overrideWith((ref) async => store),
          modelProvisionerProvider.overrideWith((ref) async => provisioner),
          sharedPreferencesProvider.overrideWithValue(preferences),
          semanticSearchStatusProvider.overrideWithValue(status),
          retrievalServiceProvider.overrideWith((ref) async => service),
        ],
        child: testApp(const SearchPage(workspaceId: 'p-u1')),
      ),
    );
    await tester.pump();
    return service;
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('results show their text, kind, date and how they were found, scoped to the workspace', (tester) async {
    final service = await pump(
      tester,
      results: SearchResults([
        hit('sessions/a', 'Struggles with fractions.', IndexKind.observation, MatchKind.semantic),
      ], MatchKind.semantic),
    );
    expect(find.textContaining('Type a word or a question'), findsOneWidget);
    await type(tester, 'fractions');
    expect(find.text('Struggles with fractions.'), findsOneWidget);
    expect(find.text('Session notes · Feb 3, 2026'), findsOneWidget);
    expect(find.text('By meaning'), findsOneWidget);
    expect(service.lastFilter!.workspaceId, 'p-u1');
    expect(service.lastFilter!.kinds, isNull);
  });

  testWidgets('keyword results are labelled by words, and an empty result says so', (tester) async {
    await pump(
      tester,
      results: SearchResults([hit('sessions/a', 'Cats.', IndexKind.summary, MatchKind.keyword)], MatchKind.keyword),
    );
    await type(tester, 'cats');
    expect(find.text('By words'), findsOneWidget);
  });

  testWidgets('an empty result says nothing was found', (tester) async {
    await pump(tester);
    await type(tester, 'zzz');
    expect(find.textContaining('Nothing found'), findsOneWidget);
  });

  testWidgets('a kind chip limits the search to that kind', (tester) async {
    final service = await pump(tester);
    await type(tester, 'cats');
    await tester.tap(find.text('Summaries'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(service.lastFilter!.kinds, {IndexKind.summary});
  });

  testWidgets('the embedding download is offered with its size while keyword search stays usable', (tester) async {
    await pump(tester, status: SemanticStatus.modelMissing);
    expect(find.text('Search by meaning'), findsWidgets);
    expect(find.textContaining('Download · '), findsOneWidget);
    expect(find.textContaining('MB'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('nothing is offered when semantic search is not possible', (tester) async {
    await pump(tester, status: SemanticStatus.unavailable);
    expect(find.textContaining('Search by meaning'), findsNothing);
  });

  testWidgets('Safari and iOS browsers see the native app recommendation once; closing it keeps it closed', (
    tester,
  ) async {
    await pump(tester, status: SemanticStatus.nativeAppRecommended);
    expect(find.textContaining('Dwino AI app'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pump();
    expect(find.textContaining('Dwino AI app'), findsNothing);
    await pump(tester, status: SemanticStatus.nativeAppRecommended, prefs: {'device.nativeAppHintSeen.v1': true});
    expect(find.textContaining('Dwino AI app'), findsNothing);
  });
}
