import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/companion/companion_widgets.dart' show CompanionToolsBar;
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/home/home_page.dart';
import 'package:dwino_ai/features/session/session_page.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';
import '../../helpers/fake_session_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  late FakeSessionRepository repo;

  Future<GoRouter> pump(
    WidgetTester tester, {
    Size size = const Size(800, 1400),
    double textScale = 1.0,
    ThemeData? theme,
  }) async {
    setWindow(tester, size);
    SharedPreferences.setMockInitialValues({CreditRequestDialogShown.key: true});
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(
      initialLocation: '/w/p-u1/home',
      routes: [
        GoRoute(
          path: '/w/:w/home',
          builder: (_, s) => Scaffold(body: HomePage(workspaceId: s.pathParameters['w']!)),
        ),
        GoRoute(
          path: '/w/:w/sessions/:s',
          builder: (_, s) => Scaffold(
            body: SessionPage(workspaceId: s.pathParameters['w']!, sessionId: s.pathParameters['s']!),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          remoteSettingsServiceProvider.overrideWithValue(
            RemoteSettingsService(
              repository: FakeConfigRepository(),
              store: MemoryLastValidStore(),
              defaults: defaultSettings,
              minFetchInterval: Duration.zero,
            ),
          ),
          currentUidProvider.overrideWithValue('u1'),
          currentProfileProvider.overrideWith((ref) => Stream.value(null)),
          currentConsentsProvider.overrideWith((ref) async => const []),
          onlineProvider.overrideWith((ref) => Stream.value(true)),
          creditBalanceProvider('p-u1')
              .overrideWith((ref) => Stream.value(const CreditBalanceView(availableMicro: 5000000, low: false))),
          sessionRepositoryProvider.overrideWithValue(repo),
          // No model pack listed: the voice models need no setup before the session opens.
          modelPackSpecsProvider.overrideWithValue(const []),
        ],
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: theme ?? lightTheme,
            locale: const Locale('en'),
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            routerConfig: router,
          ),
        ),
      ),
    );
    // The spooky style animates for ever, so it never settles.
    theme == null ? await tester.pumpAndSettle() : await tester.pump(const Duration(seconds: 1));
    return router;
  }

  setUp(() => repo = FakeSessionRepository());

  testWidgets('lists sessions newest first with the title and a day label', (tester) async {
    final now = DateTime.now();
    repo.seed('a', title: 'Old problem', updatedAt: now.subtract(const Duration(days: 40)));
    repo.seed('b', title: 'Fresh problem', updatedAt: now);
    await pump(tester);
    final fresh = tester.getTopLeft(find.text('Fresh problem')).dy;
    final old = tester.getTopLeft(find.text('Old problem')).dy;
    expect(fresh, lessThan(old));
    expect(find.textContaining('Today'), findsOneWidget);
    // New session is the shell's floating button, not part of the list.
    expect(find.text('New session'), findsNothing);
  });

  testWidgets('the tools section is followed by a muted note about more games', (tester) async {
    await pump(tester);
    final note = find.byKey(const ValueKey('home-more-games-note'));
    expect(find.text('More study games are on the way.'), findsOneWidget);
    final style = tester.widget<Text>(note).style!;
    final context = tester.element(note);
    expect(style.color, context.colors.textSecondary);
    expect(style.fontSize, lessThanOrEqualTo(13));
    // Below the tools bar and above the sessions label.
    expect(tester.getTopLeft(note).dy, greaterThan(tester.getBottomLeft(find.byType(CompanionToolsBar)).dy));
    expect(tester.getBottomLeft(note).dy, lessThan(tester.getTopLeft(find.text('Sessions')).dy));
  });

  testWidgets('an empty list shows the empty state with one New session action', (tester) async {
    await pump(tester);
    expect(find.text('Your tutor sessions will appear here.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'New session'), findsOneWidget);
  });

  testWidgets('New session creates a session and opens it with the paying workspace and the lease', (tester) async {
    final router = await pump(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'New session'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, matches(RegExp(r'^/w/p-u1/sessions/s\d+$')));
    expect(repo.sessions.length, 1);
    expect(repo.sessions.values.single.lease, isNotNull);
    expect(find.text('New session'), findsWidgets);
  });

  testWidgets('rename through the row menu changes the title', (tester) async {
    repo.seed('a', title: 'Old', updatedAt: DateTime.now());
    await pump(tester);
    await tester.tap(find.byTooltip('Session actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Quadratics');
    await tester.tap(find.widgetWithText(TextButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Quadratics'), findsOneWidget);
    expect(repo.sessions['a']!.title, 'Quadratics');
  });

  testWidgets('rename refuses an empty name', (tester) async {
    repo.seed('a', title: 'Old', updatedAt: DateTime.now());
    await pump(tester);
    await tester.tap(find.byTooltip('Session actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.widgetWithText(TextButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Use 1 to 120 characters.'), findsOneWidget);
    expect(repo.sessions['a']!.title, 'Old');
  });

  testWidgets('delete asks for confirmation, shows it is working and removes the row', (tester) async {
    repo.seed('a', title: 'Doomed', updatedAt: DateTime.now(), events: 900);
    await pump(tester);
    await tester.tap(find.byTooltip('Session actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this session?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(repo.sessions.containsKey('a'), isTrue);

    await tester.tap(find.byTooltip('Session actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repo.sessions.containsKey('a'), isFalse);
    expect(find.text('Doomed'), findsNothing);
  });

  testWidgets('a long list shows 25 rows and loads more on request', (tester) async {
    for (var i = 0; i < 30; i++) {
      repo.seed(
        's$i',
        title: 'Session $i',
        updatedAt: DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
      );
    }
    await pump(tester, size: const Size(800, 4000));
    expect(find.text('Session 29'), findsOneWidget);
    expect(find.text('Session 4'), findsNothing); // 30 sessions, the 25 newest are s5..s29
    await tester.tap(find.text('Show more'));
    await tester.pumpAndSettle();
    expect(find.text('Session 4'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('a session of a newer app version shows an update note', (tester) async {
    repo.forward['f'] = {
      'id': 'f',
      'ownerId': 'u1',
      'workspaceId': 'p-u1',
      'title': 'Future',
      'updatedAt': DateTime.now(),
    };
    await pump(tester);
    expect(find.text('Made with a newer version. Update the app to open it.'), findsOneWidget);
  });

  testWidgets('the list works at text scale 2.0 without overflow', (tester) async {
    repo.seed('a', title: 'A fairly long session title about quadratic equations', updatedAt: DateTime.now());
    await pump(tester, size: const Size(400, 800), textScale: 2.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a missing or foreign session shows not found', (tester) async {
    repo.seed('theirs', ownerId: 'u2', updatedAt: DateTime.now());
    final router = await pump(tester);
    for (final id in ['missing', 'theirs']) {
      router.go('/w/p-u1/sessions/$id');
      await tester.pumpAndSettle();
      expect(find.text('This page does not exist.'), findsOneWidget, reason: id);
      expect(find.byType(SkeletonList), findsNothing);
    }
  });

  testWidgets('a session open on another device shows the title, the read-only notice and take over', (tester) async {
    repo.seed(
      'a',
      title: 'Locked',
      updatedAt: DateTime.now(),
      lease: Lease(deviceId: 'other', expiresAt: repo.now.add(const Duration(seconds: 60))),
    );
    final router = await pump(tester);
    router.go('/w/p-u1/sessions/a');
    await tester.pumpAndSettle();
    expect(find.text('Locked'), findsOneWidget);
    expect(find.textContaining('open on another device'), findsOneWidget);
    await tester.tap(find.text('Take over'));
    await tester.pumpAndSettle();
    expect(find.textContaining('open on another device'), findsNothing);
    expect(repo.calls, contains('takeOver'));
  });

  testWidgets('Spooky at text scale 3.0 shows the home page without overflow or clipped text', (tester) async {
    final now = DateTime.now();
    for (var i = 0; i < 3; i++) {
      repo.seed('s$i', title: 'A fairly long session title about photosynthesis $i', updatedAt: now);
    }
    await pump(tester, size: const Size(420, 900), textScale: 3.0, theme: spookyTheme);
    expect(tester.takeException(), isNull);
    expect(find.text('Sessions'), findsOneWidget);
    // At this scale the rows are below the first screen: scroll to them.
    await tester.scrollUntilVisible(find.textContaining('photosynthesis 0'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('photosynthesis 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
