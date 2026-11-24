// Bug condition exploration for the browser gate (spec: startup-loading-and-browser-capability-rework, task 1,
// design Property 2). These tests encode the EXPECTED behavior and FAIL on the unfixed code. They drive the app only
// through its rendered result and provider overrides: a user agent (the `userAgentOverride` seam, which also makes the
// guard behave as on the web), a fake probe runner and the bundled Remote_Config defaults (minimum Chrome 113.0).
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/user_agent_override.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/features/auth/auth_session.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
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

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

/// Every probe the code requests timed out. A timed-out probe is reported to the unfixed code as "missing".
Future<ProbeSnapshot> _allTimedOut() async => const ProbeSnapshot(platform: _web, results: {});

/// Every probe reports "unavailable".
Future<ProbeSnapshot> _allUnavailable() async =>
    ProbeSnapshot(platform: _web, results: {for (final p in Probe.values) p: false});

/// Every probe passes.
Future<ProbeSnapshot> _allPass() async =>
    ProbeSnapshot(platform: _web, results: {for (final p in Probe.values) p: true});

class _NoAuthWatcher extends AuthSessionWatcher {
  @override
  void build() {}
}

/// Runs [body] while collecting Flutter errors, so errors of other bugs (the splash) do not fail these tests.
Future<void> _ignoringFlutterErrors(Future<void> Function() body) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (_) {};
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required String userAgent,
  required Future<ProbeSnapshot> Function() probes,
}) async {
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
      userAgentOverrideProvider.overrideWithValue(userAgent),
      probeRunnerProvider.overrideWithValue(probes),
      appVersionProvider.overrideWith((ref) async => '99.0.0'),
      authSnapshotProvider.overrideWith((ref) => Stream.value(const AuthSnapshot.signedOut())),
      authSessionWatcherProvider.overrideWith(_NoAuthWatcher.new),
      selfTestCasesProvider.overrideWithValue(const []),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: TranslationProvider(child: const MainApp()),
    ),
  );
  // Let the auth stream emit, the probes run after the first frame, and the router redirect settle.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);

  final t = AppLocale.en.buildSync();
  final unsupportedTitle = find.text(t.system.unsupportedBrowserTitle);

  group('Browser gate (isBugCondition_Browser)', () {
    testWidgets('Chrome 157.0.8103.79 with every probe timed out is not shown the unsupported-browser screen', (
      tester,
    ) async {
      await _ignoringFlutterErrors(() async {
        await _pumpApp(tester, userAgent: _chrome157, probes: _allTimedOut);
      });
      expect(
        unsupportedTitle,
        findsNothing,
        reason: 'Chrome 157 is above the minimum 113.0, so probe timeouts must not block it',
      );
    });

    testWidgets('Chrome 157.0.8103.79 with every probe unavailable is not shown the unsupported-browser screen', (
      tester,
    ) async {
      await _ignoringFlutterErrors(() async {
        await _pumpApp(tester, userAgent: _chrome157, probes: _allUnavailable);
      });
      expect(
        unsupportedTitle,
        findsNothing,
        reason: 'Chrome 157 is above the minimum 113.0, so missing probes must not block it',
      );
    });

    testWidgets('Chrome 99.0 with every probe passing is shown the unsupported-browser screen naming Chrome 99.0', (
      tester,
    ) async {
      await _ignoringFlutterErrors(() async {
        await _pumpApp(tester, userAgent: _chrome99, probes: _allPass);
      });
      expect(unsupportedTitle, findsOneWidget, reason: 'Chrome 99 is below the minimum 113.0');
      expect(
        find.textContaining('99.0'),
        findsWidgets,
        reason: 'the unsupported-browser screen must name the detected browser and version, Chrome 99.0',
      );
    });
  });
}
