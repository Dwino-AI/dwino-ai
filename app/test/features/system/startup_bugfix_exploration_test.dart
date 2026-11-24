// Bug condition exploration for the splash and the eager probes (spec: startup-loading-and-browser-capability-rework,
// task 1, design Properties 1 and 3). These tests encode the EXPECTED behavior and FAIL on the unfixed code.
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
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
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';

/// Counts how often the app asks for a probe snapshot. Every probe request is a call of this runner.
class _CountingProbes {
  int calls = 0;
  Future<ProbeSnapshot> run() async {
    calls++;
    return const ProbeSnapshot(
      platform: PlatformFacts(isWeb: true, os: 'web', arch: 'unknown'),
      results: {},
    );
  }
}

/// Counts Self_Test runs. One case per self-tested feature, so any Self_Test the app starts is counted.
class _CountingSelfTest implements SelfTestCase {
  @override
  final Feature feature;
  final void Function() onRun;
  _CountingSelfTest(this.feature, this.onRun);
  @override
  Future<Verdict> run() async {
    onRun();
    return const Verdict.pass();
  }
}

/// The sign-out watcher talks to FirebaseAuth, which a widget test has no app for. It is not part of these bugs.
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

Future<ProviderContainer> _pumpMainApp(
  WidgetTester tester, {
  required GuardInputs inputs,
  required _CountingProbes probes,
  void Function()? onSelfTest,
}) async {
  SharedPreferences.setMockInitialValues({});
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
      guardInputsProvider.overrideWith((ref) => inputs),
      probeRunnerProvider.overrideWithValue(probes.run),
      authSnapshotProvider.overrideWith((ref) => Stream.value(const AuthSnapshot.signedOut())),
      authSessionWatcherProvider.overrideWith(_NoAuthWatcher.new),
      selfTestCasesProvider.overrideWithValue([
        for (final f in Feature.values) _CountingSelfTest(f, onSelfTest ?? () {}),
      ]),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TranslationProvider(child: const MainApp()),
    ),
  );
  return container;
}

void main() {
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);

  group('Splash (isBugCondition_Splash)', () {
    testWidgets('while the guard inputs load, no Material error and no interactive logo', (tester) async {
      final probes = _CountingProbes();
      final errors = await _collectErrors(() async {
        await _pumpMainApp(tester, inputs: const GuardInputs(), probes: probes);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      });

      expect(const GuardInputs().loading, isTrue, reason: 'precondition: the guard inputs are loading');
      expect(errors, isEmpty, reason: 'Flutter reported errors while loading');
      expect(find.byType(InkWell), findsNothing, reason: 'the loading view must not contain an InkWell');
      expect(find.byType(DwinoLogo), findsNothing, reason: 'the loading view must not contain the interactive logo');
    });

    testWidgets('tapping the logo area during loading does not navigate', (tester) async {
      final probes = _CountingProbes();
      late ProviderContainer container;
      late String before;
      late String after;
      // The Material error is asserted by the test above; this one checks taps and navigation only.
      await _collectErrors(() async {
        container = await _pumpMainApp(tester, inputs: const GuardInputs(), probes: probes);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final router = container.read(appRouterProvider);
        String location() => router.routeInformationProvider.value.uri.toString();
        before = location();
        // The logo area is the centre of the window, where the splash drew the logo.
        await tester.tapAt(tester.getCenter(find.byType(MaterialApp)));
        await tester.pump(const Duration(milliseconds: 100));
        after = location();
      });
      expect(after, before, reason: 'a tap on the loading view must not navigate');
      expect(find.byType(DwinoLogo), findsNothing, reason: 'there must be no logo with a tap handler to hit');
    });
  });

  group('Probes (isBugCondition_Probe)', () {
    testWidgets('no probe and no Self_Test runs during start-up and the first frames', (tester) async {
      final probes = _CountingProbes();
      var selfTests = 0;
      // Only the probe count matters here; errors of the loading view are asserted above.
      await _collectErrors(() async {
        await _pumpMainApp(tester, inputs: const GuardInputs(), probes: probes, onSelfTest: () => selfTests++);
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      });
      expect(
        (probes: probes.calls, selfTests: selfTests),
        (probes: 0, selfTests: 0),
        reason: 'probes or Self_Tests ran at start-up, before any feature was used',
      );
    });
  });
}
