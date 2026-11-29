// Permanent regression test for the two reported start-up bugs (spec: startup-loading-and-browser-capability-rework,
// task 3.20). Keep this file: it names the symptoms.
//
// Bug 1: "No Material widget found" during start-up. A widget with an InkWell (the DwinoLogo of the old SplashView) was
//        drawn in the MaterialApp builder, above the Navigator and any Material.
// Bug 2: Chrome 157.0.8103.79 was sent to the unsupported-browser screen when a start-up probe was slow or timed out
//        (IndexedDB capped at 80 ms) or reported missing (no mediaDevices on an insecure origin).
//
// Harness and seams are the ones of startup_bugfix_exploration_test.dart, browser_gate_exploration_test.dart and
// loading_and_browser_screens_test.dart; this file only pins the reported symptoms.
import 'package:dwino_ai/features/models/model_setup_flow.dart';
import 'dart:async';

import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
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
import 'package:dwino_ai/features/system/loading_page.dart';
import 'package:dwino_ai/features/system/system_pages.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/config_fixtures.dart';
import '../helpers/fake_config_repository.dart';

const _chrome157 =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/157.0.8103.79 Safari/537.36';
const _chrome99 =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/99.0.0.0 Safari/537.36';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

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
  FlutterError.onError = (details) => errors.add(details.exceptionAsString());
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

/// Counts how often a probe snapshot was requested, and answers with [answer].
class _Probes {
  _Probes(this.answer);
  final Future<ProbeSnapshot> Function() answer;
  int calls = 0;
  Future<ProbeSnapshot> run() {
    calls++;
    return answer();
  }
}

/// Probes that answer after 5 s (far above the old 80 ms cap) with nothing conclusive.
Future<ProbeSnapshot> _slow() async {
  await Future<void>.delayed(const Duration(seconds: 5));
  return const ProbeSnapshot(platform: _web, results: {});
}

/// Probes that never finish.
Future<ProbeSnapshot> _never() => Completer<ProbeSnapshot>().future;

/// An insecure origin without `mediaDevices` and a blocked IndexedDB: every probe reports missing.
Future<ProbeSnapshot> _allMissing() async =>
    ProbeSnapshot(platform: _web, results: {for (final p in Probe.values) p: false});

Future<ProviderContainer> _pump(WidgetTester tester, {String? userAgent, GuardInputs? inputs, _Probes? probes}) async {
  SharedPreferences.setMockInitialValues({});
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
      if (probes != null) probeRunnerProvider.overrideWithValue(probes.run),
      routeScreensProvider.overrideWithValue(_screens()),
      voiceModelsStartupProvider.overrideWith((ref) {}),
      appVersionProvider.overrideWith((ref) async => '99.0.0'),
      authSnapshotProvider.overrideWith((ref) => Stream.value(const AuthSnapshot.signedOut())),
      authSessionWatcherProvider.overrideWith(_NoAuthWatcher.new),
      selfTestCasesProvider.overrideWithValue(const []),
    ],
  );
  addTearDown(container.dispose);
  if (inputs != null) container.read(_inputs.notifier).set(inputs);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TranslationProvider(child: const MainApp()),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return container;
}

/// Plain screens, so no Firebase widget is built. The home screen is the marker of "the normal app".
RouteScreens _screens() {
  Widget label(String text) => Material(child: Text(text));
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
    session: (id, sid) => label('session $id $sid'),
    workspaceScreen: (id, name) => label('$name $id'),
  );
}

void main() {
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);

  final t = AppLocale.en.buildSync();

  group('Bug 1: "No Material widget found" during start-up', () {
    testWidgets('while the guard inputs load, no error is reported and the loading page has no InkWell', (
      tester,
    ) async {
      final errors = await _collectErrors(() async {
        await _pump(tester, inputs: const GuardInputs());
      });
      expect(errors, isEmpty, reason: 'start-up must not report a Flutter error (e.g. "No Material widget found")');
      expect(errors.where((e) => e.contains('No Material widget found')), isEmpty);
      expect(find.byType(LoadingPage), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
      expect(
        find.byType(DwinoLogo),
        findsNothing,
        reason: 'the interactive logo must not be drawn above the Navigator',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('every loading widget has a Material ancestor', (tester) async {
      await _collectErrors(() async {
        await _pump(tester, inputs: const GuardInputs());
      });
      final loading = find.byType(LoadingPage);
      expect(loading, findsOneWidget);
      expect(
        find.ancestor(of: find.byType(CircularProgressIndicator), matching: find.byType(Material)),
        findsWidgets,
        reason: 'the indicator must sit under the loading page Scaffold/Material',
      );
    });

    testWidgets('the detector works: an InkWell logo above the Navigator reports "No Material widget found"', (
      tester,
    ) async {
      // Reproduces the original splash shape, so this suite fails loudly if the checks above stop seeing the bug.
      final errors = await _collectErrors(() async {
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              theme: lightTheme,
              home: const Scaffold(),
              builder: (context, child) => Stack(
                children: [
                  ?child,
                  const Positioned.fill(child: Center(child: DwinoLogo())),
                ],
              ),
            ),
          ),
        );
      });
      expect(errors.any((e) => e.contains('No Material widget found')), isTrue);
    });

    testWidgets('tapping the loading page does not navigate, and the deep link survives until the inputs arrive', (
      tester,
    ) async {
      late ProviderContainer container;
      await _collectErrors(() async {
        container = await _pump(tester, inputs: const GuardInputs());
        container.read(appRouterProvider).go('/w/p-u1/sessions/s1');
        await tester.pump(const Duration(milliseconds: 100));
      });
      String location() => container.read(appRouterProvider).routeInformationProvider.value.uri.path;
      await tester.tapAt(tester.getCenter(find.byType(LoadingPage)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(location(), '/w/p-u1/sessions/s1');

      container.read(_inputs.notifier).set(_ready);
      await tester.pumpAndSettle();
      expect(find.text('session p-u1 s1'), findsOneWidget);
    });
  });

  group('Bug 2: Chrome 157.0.8103.79 sent to the unsupported-browser screen', () {
    final unsupportedTitle = find.text(t.system.unsupportedBrowserTitle);

    for (final (name, answer) in <(String, Future<ProbeSnapshot> Function())>[
      ('probes slower than the old 80 ms cap', _slow),
      ('probes that never finish (timed out)', _never),
      ('probes that all report missing (insecure origin, no mediaDevices, blocked IndexedDB)', _allMissing),
    ]) {
      testWidgets('shows the normal app with $name', (tester) async {
        final probes = _Probes(answer);
        await _collectErrors(() async {
          await _pump(tester, userAgent: _chrome157, probes: probes);
        });
        expect(unsupportedTitle, findsNothing, reason: 'Chrome 157 meets the minimum 113.0');
        expect(find.text('sign-in'), findsOneWidget, reason: 'the normal app (sign-in for a signed-out user) is shown');
        expect(probes.calls, 0, reason: 'no probe runs at start-up');
      });
    }

    // The guard inputs are the real ones in these tests: the browser verdict feeds them.
    testWidgets('Chrome 99.0 is shown the unsupported-browser screen naming Chrome 99.0 (numeric comparison)', (
      tester,
    ) async {
      await _collectErrors(() async {
        await _pump(
          tester,
          userAgent: _chrome99,
          probes: _Probes(() async => ProbeSnapshot(platform: _web, results: {for (final p in Probe.values) p: true})),
        );
      });
      expect(unsupportedTitle, findsOneWidget);
      expect(find.textContaining('Chrome 99'), findsWidgets);
      expect(find.text('sign-in'), findsNothing);
    });
  });
}
