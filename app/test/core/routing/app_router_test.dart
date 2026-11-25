import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/routing/app_router.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';

class _Inputs extends Notifier<GuardInputs> {
  @override
  GuardInputs build() => const GuardInputs(auth: GuardAuth.signedOut);
  void set(GuardInputs value) => state = value;
}

final _inputs = NotifierProvider<_Inputs, GuardInputs>(_Inputs.new);

Widget _label(String text) => Material(child: Text(text));

final _screens = RouteScreens(
  splash: () => _label('splash'),
  signIn: () => _label('sign-in'),
  verifyEmail: () => _label('verify'),
  onboarding: () => _label('onboarding'),
  blocking: (kind) => _label('blocking ${kind.name}'),
  noAccess: ({required notFound}) => _label(notFound ? 'not found' : 'no access'),
  settings: (section) => _label('settings $section'),
  accountDeleting: () => _label('account deleting'),
  workspaceShell: (id, location, child) => Column(
    children: [
      Text('shell $id'),
      Expanded(child: child),
    ],
  ),
  home: (id) => _label('home $id'),
  session: (id, sid) => _label('session $id $sid'),
  workspaceScreen: (id, name) => _label('$name $id'),
);

const _complete = GuardInputs(
  auth: GuardAuth.signedIn,
  uid: 'u1',
  verified: true,
  onboardingComplete: true,
  legalCurrent: true,
  memberships: {'p-u1'},
);

GuardInputs _signedIn({bool verified = true, bool onboarding = true}) => GuardInputs(
  auth: GuardAuth.signedIn,
  uid: 'u1',
  verified: verified,
  onboardingComplete: onboarding,
  legalCurrent: onboarding,
  memberships: const {'p-u1'},
);

Future<(ProviderContainer, GoRouter)> _pump(WidgetTester tester) async {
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
      routeScreensProvider.overrideWithValue(_screens),
      guardInputsProvider.overrideWith((ref) => ref.watch(_inputs)),
    ],
  );
  addTearDown(container.dispose);
  // Listened like the app does (MainApp watches it); an unlistened provider is paused.
  final router = container.listen(appRouterProvider, (_, _) {}).read();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return (container, router);
}

/// The location the platform sees (the browser URL on web).
String _location(GoRouter router) => router.routeInformationProvider.value.uri.path;

void main() {
  // Set by bootstrap(): pushed screens update the URL, so browser back and forward walk the same history.
  setUpAll(() => GoRouter.optionURLReflectsImperativeAPIs = true);

  testWidgets('a deep link survives sign-up and verification and opens once everything is set up', (tester) async {
    final (container, router) = await _pump(tester);
    router.go('/w/p-u1/sessions/s1');
    await tester.pumpAndSettle();
    expect(_location(router), '/sign-in');
    expect(container.read(targetPathStoreProvider).read(), '/w/p-u1/sessions/s1');

    container.read(_inputs.notifier).set(_signedIn(verified: false, onboarding: false));
    await tester.pumpAndSettle();
    expect(_location(router), '/verify-email');

    container.read(_inputs.notifier).set(_signedIn(onboarding: false));
    await tester.pumpAndSettle();
    expect(_location(router), '/onboarding');

    container.read(_inputs.notifier).set(_signedIn());
    await tester.pumpAndSettle();
    expect(_location(router), '/w/p-u1/sessions/s1');
    expect(find.text('session p-u1 s1'), findsOneWidget);
    // Restored exactly once.
    expect(container.read(targetPathStoreProvider).read(), isNull);
  });

  testWidgets('a nested route stays put when opened directly (refresh)', (tester) async {
    final (container, router) = await _pump(tester);
    container.read(_inputs.notifier).set(_complete);
    router.go('/w/p-u1/credits');
    await tester.pumpAndSettle();
    expect(_location(router), '/w/p-u1/credits');
    expect(find.text('shell p-u1'), findsOneWidget);
    expect(find.text('credits p-u1'), findsOneWidget);
  });

  testWidgets('settings opens inside the navigation shell, which is not bound to a workspace there', (tester) async {
    final (container, router) = await _pump(tester);
    container.read(_inputs.notifier).set(_complete);
    router.go('/w/p-u1/home');
    await tester.pumpAndSettle();
    router.go('/settings/memory');
    await tester.pumpAndSettle();
    expect(_location(router), '/settings/memory');
    expect(find.text('shell null'), findsOneWidget);
    expect(find.text('settings memory'), findsOneWidget);
  });

  testWidgets('back returns to the previous entry after a push', (tester) async {
    final (container, router) = await _pump(tester);
    container.read(_inputs.notifier).set(_complete);
    router.go('/w/p-u1/home');
    await tester.pumpAndSettle();
    router.push('/settings/account');
    await tester.pumpAndSettle();
    expect(_location(router), '/settings/account');
    router.pop();
    await tester.pumpAndSettle();
    expect(_location(router), '/w/p-u1/home');
  });

  testWidgets('a foreign workspace shows no access and a malformed tool is not found', (tester) async {
    final (container, router) = await _pump(tester);
    container.read(_inputs.notifier).set(_complete);
    router.go('/w/someone-else/home');
    await tester.pumpAndSettle();
    expect(find.text('no access'), findsOneWidget);
    router.go('/w/p-u1/tools/hack');
    await tester.pumpAndSettle();
    expect(find.text('not found'), findsOneWidget);
  });

  testWidgets('maintenance blocks every route and clears by itself', (tester) async {
    final (container, router) = await _pump(tester);
    container.read(_inputs.notifier).set(_withBlocking(_complete, BlockingState.maintenance));
    router.go('/w/p-u1/home');
    await tester.pumpAndSettle();
    expect(find.text('blocking maintenance'), findsOneWidget);
    container.read(_inputs.notifier).set(_complete);
    await tester.pumpAndSettle();
    expect(_location(router), '/w/p-u1/home');
  });
}

GuardInputs _withBlocking(GuardInputs i, BlockingState b) => GuardInputs(
  blocking: b,
  auth: i.auth,
  uid: i.uid,
  verified: i.verified,
  onboardingComplete: i.onboardingComplete,
  legalCurrent: i.legalCurrent,
  memberships: i.memberships,
);
