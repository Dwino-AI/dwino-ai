// Widget tests for the loading page and the browser screens (spec: startup-loading-and-browser-capability-rework,
// task 3.19, requirements 2.2, 2.3, 2.3a, 2.7a, 2.9a, 2.10).
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/features/models/model_setup_flow.dart';
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/user_agent_override.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/routing/app_router.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/widgets/dwino_ai_logo.dart';
import 'package:dwino_ai/features/auth/auth_session.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/features/home/session_list_view.dart';
import 'package:dwino_ai/features/session/session_page.dart';
import 'package:dwino_ai/features/system/browser_warning_banner.dart';
import 'package:dwino_ai/features/system/loading_page.dart';
import 'package:dwino_ai/features/system/system_pages.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';

const _chrome157 =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/157.0.8103.79 Safari/537.36';
const _chrome99 =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/99.0.0.0 Safari/537.36';
const _bot = 'Mozilla/5.0 (compatible; Bot)';
const _otherUnknown = 'SomeOtherAgent/1.0';
const _iphoneSafari18 =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/18.2 Mobile/15E148 Safari/604.1';
const _macSafari18 =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Version/18.1 Safari/605.1.15';

const _ready = GuardInputs(
  auth: GuardAuth.signedIn,
  uid: 'u1',
  verified: true,
  onboardingComplete: true,
  legalCurrent: true,
  memberships: {'p-u1'},
);

class _Inputs extends Notifier<GuardInputs> {
  @override
  GuardInputs build() => const GuardInputs();
  void set(GuardInputs value) => state = value;
}

final _inputs = NotifierProvider<_Inputs, GuardInputs>(_Inputs.new);

class _NoAuthWatcher extends AuthSessionWatcher {
  @override
  void build() {}
}

/// Collects every Flutter error reported while [body] runs, then restores the handler before any expect.
Future<List<String>> _collectErrors(Future<void> Function() body) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.exceptionAsString().split('\n').first);
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

/// Plain screens, so no Firebase widget is built. [built] records which route screens were built.
RouteScreens _screens(List<String> built, {bool realSession = false}) {
  Widget label(String text) {
    built.add(text);
    return Material(child: Text(text));
  }

  return RouteScreens(
    splash: () => label('splash'),
    signIn: () => label('sign-in'),
    verifyEmail: () => label('verify'),
    onboarding: () => label('onboarding'),
    blocking: (kind) => BlockingPage(kind: kind),
    noAccess: ({required notFound}) => label('no-access'),
    settings: (section) => label('settings'),
    accountDeleting: () => label('account-deleting'),
    workspaceShell: (id, location, child) => child,
    home: (id) => label('home $id'),
    session: (id, sid) => realSession ? SessionPage(workspaceId: id, sessionId: sid) : label('session $id $sid'),
    workspaceScreen: (id, name) => name.startsWith('tools/') ? const NotAvailableYet() : label('$name $id'),
  );
}

class _Harness {
  final ProviderContainer container;
  final SharedPreferences prefs;
  _Harness(this.container, this.prefs);
  GoRouter get router => container.read(appRouterProvider);
  String get location => router.routeInformationProvider.value.uri.path;
}

/// Pumps [MainApp]. With [inputs] the guard inputs are driven by the test, otherwise the real provider runs.
Future<_Harness> _pump(
  WidgetTester tester, {
  String? userAgent,
  GuardInputs? inputs,
  List<String>? built,
  bool realSession = false,
  Map<String, Object> prefsValues = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  PackageInfo.setMockInitialValues(
    appName: 'dwino',
    packageName: 'ai.dwino',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  final prefs = await SharedPreferences.getInstance();
  final settings = RemoteSettingsService(
    repository: FakeConfigRepository(),
    store: MemoryLastValidStore(),
    defaults: defaultSettings,
    minFetchInterval: Duration.zero,
  );
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      remoteSettingsServiceProvider.overrideWithValue(settings),
      if (userAgent != null) userAgentOverrideProvider.overrideWithValue(userAgent),
      if (inputs != null) guardInputsProvider.overrideWith((ref) => ref.watch(_inputs)),
      if (built != null) routeScreensProvider.overrideWithValue(_screens(built, realSession: realSession)),
      appVersionProvider.overrideWith((ref) async => '99.0.0'),
      authSnapshotProvider.overrideWith((ref) => Stream.value(const AuthSnapshot.signedOut())),
      authSessionWatcherProvider.overrideWith(_NoAuthWatcher.new),
      selfTestCasesProvider.overrideWithValue(const []),
      voiceModelsStartupProvider.overrideWith((ref) {}),
    ],
  );
  addTearDown(container.dispose);
  // A previous app in the same test is unmounted first, and its scheduled provider disposal is let run.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  if (inputs != null) container.read(_inputs.notifier).set(inputs);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TranslationProvider(child: const MainApp()),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return _Harness(container, prefs);
}

void main() {
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);

  final t = AppLocale.en.buildSync();

  group('LoadingPage', () {
    testWidgets('has its own Scaffold, an indicator, no InkWell, no DwinoLogo and no tap target', (tester) async {
      final errors = await _collectErrors(() async {
        // A bare WidgetsApp-like host with no Material ancestor above the page: the page must bring its own.
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(theme: lightTheme, builder: (context, _) => const LoadingPage()),
          ),
        );
      });
      expect(errors, isEmpty);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
      expect(find.byType(InkResponse), findsNothing);
      expect(find.byType(DwinoLogo), findsNothing);
      expect(find.byType(GestureDetector), findsNothing);
      expect(find.byType(IconButton), findsNothing);
      expect(find.byType(ButtonStyleButton), findsNothing);
    });
  });

  group('MainApp while the guard inputs load', () {
    testWidgets('shows the loading page, then the deep link, and no other route in between', (tester) async {
      final built = <String>[];
      late _Harness h;
      final errors = await _collectErrors(() async {
        h = await _pump(tester, inputs: const GuardInputs(), built: built);
        // The user asks for a deep link while the inputs still load.
        h.router.go('/w/p-u1/sessions/s1');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(LoadingPage), findsOneWidget, reason: 'the loading page replaces the router child');
        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(InkWell), findsNothing);
        expect(h.location, '/w/p-u1/sessions/s1', reason: 'the requested location is kept while loading');
        expect(built, isEmpty, reason: 'no route screen is built while loading');

        h.container.read(_inputs.notifier).set(_ready);
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty, reason: 'no Flutter error, so no "No Material widget found"');
      expect(find.byType(LoadingPage), findsNothing);
      expect(find.text('session p-u1 s1'), findsOneWidget);
      expect(h.location, '/w/p-u1/sessions/s1');
      expect(built.toSet(), {'session p-u1 s1'}, reason: 'no other route was built in between');
    });

    testWidgets('tapping the loading page does not navigate', (tester) async {
      late _Harness h;
      await _collectErrors(() async {
        h = await _pump(tester, inputs: const GuardInputs(), built: <String>[]);
      });
      final before = h.location;
      await tester.tapAt(tester.getCenter(find.byType(LoadingPage)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.location, before);
      expect(find.byType(LoadingPage), findsOneWidget);
    });
  });

  group('Unsupported-browser page', () {
    testWidgets('names the detected browser and version and lists the minimums', (tester) async {
      await _pump(tester, userAgent: _chrome99);
      expect(find.text(t.system.unsupportedBrowserTitle), findsOneWidget);
      expect(find.textContaining('Chrome 99'), findsWidgets, reason: 'detected browser and version');
      expect(find.text(t.system.minimumVersionsTitle), findsOneWidget);
      expect(find.textContaining('113'), findsWidgets, reason: 'the Chrome minimum from cfg_browser_support');
    });

    testWidgets('a supported Chrome sees neither the unsupported screen nor the warning', (tester) async {
      await _pump(tester, userAgent: _chrome157, built: <String>[]);
      expect(find.text(t.system.unsupportedBrowserTitle), findsNothing);
      expect(find.textContaining('does not recognize this browser'), findsNothing);
    });
  });

  group('Unknown-browser warning banner', () {
    final warning = find.textContaining('does not recognize this browser');

    testWidgets('shows for an unknown browser without blocking, and a dismissal is remembered for that browser', (
      tester,
    ) async {
      final built = <String>[];
      var h = await _pump(tester, userAgent: _bot, inputs: _ready, built: built);
      expect(warning, findsOneWidget);
      expect(find.text(t.system.unsupportedBrowserTitle), findsNothing, reason: 'an unknown browser is not blocked');

      // Without a dismissal it stays for the session, also after navigation.
      h.router.go('/settings');
      await tester.pumpAndSettle();
      expect(warning, findsOneWidget);

      await tester.tap(find.byTooltip(t.common.dismiss));
      await tester.pump();
      expect(warning, findsNothing);
      final key = '$kBrowserWarningDismissedPrefix${browserFingerprint(_bot)}';
      expect(h.prefs.getBool(key), isTrue);

      // A later session of the same browser: still dismissed.
      h = await _pump(tester, userAgent: _bot, inputs: _ready, built: built, prefsValues: {key: true});
      expect(warning, findsNothing);

      // Another unknown browser has its own dismissal.
      h = await _pump(tester, userAgent: _otherUnknown, inputs: _ready, built: built, prefsValues: {key: true});
      expect(warning, findsOneWidget);
    });

    testWidgets('an undismissed warning shows again in a new session', (tester) async {
      await _pump(tester, userAgent: _bot, inputs: _ready, built: <String>[]);
      expect(warning, findsOneWidget);
      await _pump(tester, userAgent: _bot, inputs: _ready, built: <String>[]);
      expect(warning, findsOneWidget);
    });
  });

  group('WebKit below 26: tutor sessions are unavailable, the rest opens', () {
    testWidgets('iOS: deep link to a session shows the iOS app message, tools and home open', (tester) async {
      await _pump(tester, userAgent: _iphoneSafari18, inputs: _ready, built: <String>[], realSession: true);
      expect(find.text(t.system.unsupportedBrowserTitle), findsNothing, reason: 'WebKit below 26 is not blocked');

      final h = _Harness(ProviderScope.containerOf(tester.element(find.byType(MainApp))), await _prefs());
      h.router.go('/w/p-u1/sessions/s1');
      await tester.pumpAndSettle();
      expect(find.text(t.capability.tutorUnavailableIos), findsOneWidget);

      h.router.go('/w/p-u1/tools/quiz');
      await tester.pumpAndSettle();
      expect(find.byType(NotAvailableYet), findsOneWidget, reason: 'Companion_Tools still open');

      h.router.go('/w/p-u1/home');
      await tester.pumpAndSettle();
      expect(find.text('home p-u1'), findsOneWidget);
    });

    testWidgets('macOS Safari: deep link to a session shows the macOS app message', (tester) async {
      await _pump(tester, userAgent: _macSafari18, inputs: _ready, built: <String>[], realSession: true);
      final h = _Harness(ProviderScope.containerOf(tester.element(find.byType(MainApp))), await _prefs());
      h.router.go('/w/p-u1/sessions/s1');
      await tester.pumpAndSettle();
      expect(find.text(t.capability.tutorUnavailableMacos), findsOneWidget);
    });

    testWidgets('creating a session from the list shows the app message and does not start', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = RemoteSettingsService(
        repository: FakeConfigRepository(),
        store: MemoryLastValidStore(),
        defaults: defaultSettings,
        minFetchInterval: Duration.zero,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            remoteSettingsServiceProvider.overrideWithValue(settings),
            userAgentOverrideProvider.overrideWithValue(_iphoneSafari18),
            modelPackSpecsProvider.overrideWithValue(const []),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: lightTheme,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) =>
                      TextButton(onPressed: () => startSession(context, ref, 'p-u1'), child: const Text('new session')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('new session'));
      await tester.pumpAndSettle();
      expect(find.text(t.capability.tutorUnavailableIos), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });
}

Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();
