// Preservation (spec: startup-loading-and-browser-capability-rework, task 2, design Property 4).
// 3.3: a known browser at or above the minimum shows the normal app. 3.6: native builds never show the
// unsupported-browser screen, whatever the probes say. Driven through the rendered app, the `userAgentOverride` seam,
// a fake probe runner and the bundled Remote_Config defaults (minimum Chrome 113.0).
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/user_agent_override.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/routing/app_router.dart';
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
const _chrome113 =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/113.0.0.0 Safari/537.36';

class _NoAuthWatcher extends AuthSessionWatcher {
  @override
  void build() {}
}

Future<ProbeSnapshot> Function() _probes({required bool web, required bool pass}) =>
    () async => ProbeSnapshot(
      platform: PlatformFacts(isWeb: web, os: web ? 'web' : 'android', arch: 'unknown'),
      results: {for (final p in Probe.values) p: pass},
    );

Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  String? userAgent,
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
      if (userAgent != null) userAgentOverrideProvider.overrideWithValue(userAgent),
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
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return container;
}

/// The splash error of the original bug is not what these tests check; ignore Flutter errors while pumping.
Future<void> _ignoringFlutterErrors(Future<void> Function() body) async {
  final previous = FlutterError.onError;
  FlutterError.onError = (_) {};
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
}

void main() {
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);
  final t = AppLocale.en.buildSync();
  String location(ProviderContainer c) => c.read(appRouterProvider).routeInformationProvider.value.uri.path;

  for (final ua in [_chrome157, _chrome113]) {
    testWidgets('known browser at or above the minimum with every probe passing shows the normal app: $ua', (
      tester,
    ) async {
      late ProviderContainer c;
      await _ignoringFlutterErrors(() async {
        c = await _pumpApp(tester, userAgent: ua, probes: _probes(web: true, pass: true));
      });
      expect(find.text(t.system.unsupportedBrowserTitle), findsNothing);
      expect(location(c), isNot('/unsupported-browser'));
      // A signed-out visitor of the normal app lands on the sign-in screen.
      expect(location(c), '/sign-in');
    });
  }

  for (final pass in [true, false]) {
    testWidgets(
      'native build with every probe ${pass ? 'passing' : 'failing'} never shows the unsupported-browser screen',
      (tester) async {
        late ProviderContainer c;
        await _ignoringFlutterErrors(() async {
          c = await _pumpApp(tester, probes: _probes(web: false, pass: pass));
        });
        expect(find.text(t.system.unsupportedBrowserTitle), findsNothing);
        expect(location(c), '/sign-in');
      },
    );
  }
}
