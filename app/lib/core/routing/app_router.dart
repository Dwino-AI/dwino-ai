import 'dart:async';

import 'package:dwino_ai/core/design/page_transitions.dart';
import 'package:dwino_ai/core/remote_config/config_activation_observer.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:dwino_ai/core/sessions/processing/session_open_guard.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/widgets/standard_only_scope.dart';
import 'package:dwino_ai/core/data/models/enums.dart' show CompanionTool;
import 'package:dwino_ai/features/companion/companion_pages.dart';
import 'package:dwino_ai/features/search/search_page.dart';
import 'package:dwino_ai/features/account/account_deleting_page.dart';
import 'package:dwino_ai/features/auth/login_page.dart';
import 'package:dwino_ai/features/credits/credits_page.dart';
import 'package:dwino_ai/features/home/home_page.dart';
import 'package:dwino_ai/features/home/session_list_view.dart' show NewSessionButton;
import 'package:dwino_ai/features/session/session_page.dart';
import 'package:dwino_ai/features/onboarding/onboarding_page.dart';
import 'package:dwino_ai/features/settings/settings_page.dart';
import 'package:dwino_ai/features/system/loading_page.dart';
import 'package:dwino_ai/features/system/system_pages.dart';
import 'package:dwino_ai/features/workspace/workspace_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/routing/app_router.g.dart';

/// Fires when the guard inputs change, so the redirect is re-evaluated without recreating the router.
class _GuardRefresh extends ChangeNotifier {
  void fire() => notifyListeners();
}

/// The screen behind each route. Tests override it with plain widgets so no Firebase widget is built.
class RouteScreens {
  final Widget Function() splash;
  final Widget Function() signIn;
  final Widget Function() verifyEmail;
  final Widget Function() onboarding;
  final Widget Function(BlockingKind kind) blocking;
  final Widget Function({required bool notFound}) noAccess;
  final Widget Function(String? section) settings;
  final Widget Function() accountDeleting;

  /// [workspaceId] is null on the Settings routes, which are not bound to a workspace: the shell shows the
  /// Active_Workspace there.
  final Widget Function(String? workspaceId, String location, Widget child) workspaceShell;
  final Widget Function(String workspaceId) home;
  final Widget Function(String workspaceId, String sessionId) session;
  final Widget Function(String workspaceId, String name) workspaceScreen;

  const RouteScreens({
    required this.splash,
    required this.signIn,
    required this.verifyEmail,
    required this.onboarding,
    required this.blocking,
    required this.noAccess,
    required this.settings,
    required this.accountDeleting,
    required this.workspaceShell,
    required this.home,
    required this.session,
    required this.workspaceScreen,
  });
}

@Riverpod(keepAlive: true)
RouteScreens routeScreens(Ref ref) => RouteScreens(
  splash: () => const LoadingPage(),
  signIn: () => const LoginPage(),
  verifyEmail: () => const EmailVerificationPage(),
  onboarding: () => const OnboardingPage(),
  blocking: (kind) => BlockingPage(kind: kind),
  noAccess: ({required notFound}) => NoAccessPage(notFound: notFound),
  settings: (section) => SettingsPage(section: section),
  accountDeleting: () => const AccountDeletingPage(),
  workspaceShell: (id, location, child) => WorkspaceShell(
    workspaceId: id,
    location: location,
    // New session floats over the session list of the home tab.
    floatingAction: id != null && location.endsWith('/home') ? NewSessionButton(workspaceId: id) : null,
    child: child,
  ),
  home: (id) => HomePage(workspaceId: id),
  session: (workspaceId, sessionId) => SessionPage(workspaceId: workspaceId, sessionId: sessionId),
  // Tools arrive with their tasks.
  workspaceScreen: (id, name) => switch (name) {
    'credits' => CreditsPage(workspaceId: id),
    'search' => SearchPage(workspaceId: id),
    'tools/summarize' => CompanionToolPage(workspaceId: id, tool: CompanionTool.summarize),
    'tools/translate' => CompanionToolPage(workspaceId: id, tool: CompanionTool.translate),
    'tools/quiz' => CompanionToolPage(workspaceId: id, tool: CompanionTool.quiz),
    'tools/game' => CompanionToolPage(workspaceId: id, tool: CompanionTool.game),
    _ => const NotAvailableYet(),
  },
);

/// Extra navigator observers (for example screen-view analytics).
@Riverpod(keepAlive: true)
List<NavigatorObserver> routerObservers(Ref ref) => const [];

Page<void> _page(GoRouterState state, Widget child) =>
    DwinoPage<void>(key: state.pageKey, name: state.uri.path, child: child);

GoRoute _simple(String path, Widget Function(GoRouterState s) build) =>
    GoRoute(path: path, pageBuilder: (context, state) => _page(state, build(state)));

/// The key of the router's root navigator. App-level dialogs (the first-time processing dialog) use its context,
/// because the app builder sits above the navigator.
@Riverpod(keepAlive: true)
GlobalKey<NavigatorState> rootNavigatorKey(Ref ref) => GlobalKey<NavigatorState>(debugLabel: 'root');

/// One router for the app lifetime (Requirement 3).
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final screens = ref.watch(routeScreensProvider);
  final refresh = _GuardRefresh();
  ref.listen(guardInputsProvider, (_, _) => refresh.fire());
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: ref.watch(rootNavigatorKeyProvider),
    initialLocation: AppPaths.root,
    refreshListenable: refresh,
    observers: [
      ConfigActivationObserver(ref.read(remoteSettingsServiceProvider)),
      ...ref.read(routerObserversProvider),
    ],
    redirect: (context, state) {
      final store = ref.read(targetPathStoreProvider);
      final result = resolveRedirect(ref.read(guardInputsProvider).withTarget(store.read()), state.uri.path);
      switch (result.target) {
        case TargetChange.keep:
          break;
        case TargetChange.store:
          store.write(result.storeValue!);
        case TargetChange.clear:
          store.clear();
      }
      return result.redirect;
    },
    errorPageBuilder: (context, state) => _page(state, screens.noAccess(notFound: true)),
    routes: [
      _simple(AppPaths.root, (_) => screens.splash()),
      _simple(AppPaths.signIn, (_) => StandardOnlyScope(child: screens.signIn())),
      _simple(AppPaths.verifyEmail, (_) => StandardOnlyScope(child: screens.verifyEmail())),
      _simple(AppPaths.onboarding, (_) => screens.onboarding()),
      _simple(AppPaths.updateRequired, (_) => screens.blocking(BlockingKind.updateRequired)),
      _simple(AppPaths.maintenance, (_) => screens.blocking(BlockingKind.maintenance)),
      _simple(AppPaths.unsupportedBrowser, (_) => screens.blocking(BlockingKind.unsupportedBrowser)),
      _simple(AppPaths.noAccess, (_) => screens.noAccess(notFound: false)),
      _simple(AppPaths.notFound, (_) => screens.noAccess(notFound: true)),
      _simple(AppPaths.accountDeleting, (_) => screens.accountDeleting()),
      GoRoute(path: '/w/:workspaceId', redirect: (_, s) => AppPaths.home(s.pathParameters['workspaceId']!)),
      // The Tutor session is full screen, outside the navigation shell.
      GoRoute(
        path: '/w/:workspaceId/sessions/:sessionId',
        // A session being processed shows the processing dialog instead of opening (Requirement 55.16): a deep link
        // or any other navigation lands on the workspace home, and Cancel processing then opens the session.
        redirect: (_, s) {
          final workspaceId = s.pathParameters['workspaceId']!;
          final sessionId = s.pathParameters['sessionId']!;
          final guard = ref.read(sessionOpenGuardProvider);
          if (!guard.isBlocked(sessionId)) return null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(
              guard.prompt(
                sessionId,
                open: () => ref.read(appRouterProvider).push<void>(AppPaths.session(workspaceId, sessionId)),
              ),
            );
          });
          return AppPaths.home(workspaceId);
        },
        pageBuilder: (context, s) =>
            _page(s, screens.session(s.pathParameters['workspaceId']!, s.pathParameters['sessionId']!)),
      ),
      ShellRoute(
        pageBuilder: (context, state, child) =>
            NoTransitionPage(child: screens.workspaceShell(state.pathParameters['workspaceId'], state.uri.path, child)),
        routes: [
          _simple('/w/:workspaceId/home', (s) => screens.home(s.pathParameters['workspaceId']!)),
          for (final name in ['search', 'credits'])
            _simple('/w/:workspaceId/$name', (s) => screens.workspaceScreen(s.pathParameters['workspaceId']!, name)),
          // Settings is a destination of the navigation like the workspace tabs, but not bound to a workspace.
          _simple(AppPaths.settings, (_) => screens.settings(null)),
          _simple('${AppPaths.settings}/:section', (s) => screens.settings(s.pathParameters['section'])),
          GoRoute(
            path: '/w/:workspaceId/tools/:tool',
            redirect: (_, s) => const {'summarize', 'translate', 'quiz', 'game'}.contains(s.pathParameters['tool'])
                ? null
                : AppPaths.notFound,
            pageBuilder: (context, s) => _page(
              s,
              screens.workspaceScreen(s.pathParameters['workspaceId']!, 'tools/${s.pathParameters['tool']}'),
            ),
          ),
        ],
      ),
    ],
  );
  // Screen views use the route pattern (for example `/w/:workspaceId/home`), never a path with ids.
  final analytics = ref.read(analyticsServiceProvider);
  String? lastScreen;
  void reportScreen() {
    final pattern = router.routerDelegate.currentConfiguration.fullPath;
    if (pattern.isEmpty || pattern == lastScreen) return;
    lastScreen = pattern;
    analytics.log(ScreenView(pattern));
  }

  router.routerDelegate.addListener(reportScreen);
  ref.onDispose(() => router.routerDelegate.removeListener(reportScreen));
  ref.onDispose(router.dispose);
  return router;
}
