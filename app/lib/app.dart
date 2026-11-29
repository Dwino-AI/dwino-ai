import 'package:dwino_ai/core/ai/ai_providers.dart';
import 'package:dwino_ai/core/perf/perf_probe.dart';
import 'package:dwino_ai/core/search/index_sync_providers.dart';
import 'package:dwino_ai/features/models/model_setup_flow.dart';
import 'package:dwino_ai/features/system/browser_warning_banner.dart';
import 'package:dwino_ai/features/system/semantic_fallback_banner.dart';
import 'package:dwino_ai/features/system/update_banner.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/design/tokens.dart' show UiStyle;
import 'package:dwino_ai/core/widgets/spider_host.dart';
import 'package:dwino_ai/core/widgets/ui_style_toast.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_ui_localizations/firebase_ui_localizations.dart';
import 'package:dwino_ai/core/routing/app_router.dart';
import 'package:dwino_ai/features/session/processing/processing_intro_dialog.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/core/routing/guard_inputs_provider.dart';
import 'package:dwino_ai/features/auth/auth_session.dart';
import 'package:dwino_ai/features/system/loading_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void _showProcessingIntro(WidgetRef ref) {
  final context = ref.read(rootNavigatorKeyProvider).currentContext;
  if (context == null) return;
  ProcessingIntroDialog.show(
    context,
  ).whenComplete(() => ref.read(sessionProcessingProvider.notifier).acknowledgeIntro());
}

/// Root widget: one router for the app lifetime, with a loading page while the Route_Guard inputs load.
class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sign-out clean-up and the revoked-account check live for the whole app.
    ref.watch(authSessionWatcherProvider);
    // Settles cloud calls that finished before a crash or restart, once per signed-in user (Requirement 52.7).
    ref.watch(creditRecoveryProvider);
    // Applies the `analytics` kill switch whenever Remote_Config changes it.
    ref.watch(telemetrySyncProvider);
    // Logs frame and memory numbers when the build was started with PERF_PROBE=true (Requirement 40.12).
    ref.watch(perfProbeProvider);
    // Keeps the search index current after the first frame, for a signed-in user in the foreground (Requirement 33).
    ref.watch(indexSyncStartupProvider);
    // Downloads and checks the two required voice models in the background, so a session opens with them ready.
    ref.watch(voiceModelsStartupProvider);
    // Finishes session deletions that were interrupted (Requirement 18.8).
    ref.watch(sessionDeletionResumeProvider);
    // The first-time processing dialog (Requirement 55.12): the job waits until it is dismissed.
    ref.listen(sessionProcessingProvider.select((s) => s.awaitingIntro), (_, due) {
      if (due) _showProcessingIntro(ref);
    });
    final loading = ref.watch(guardInputsProvider.select((g) => g.loading));
    final spooky = ref.watch(uiStyleChoiceProvider) == UiStyle.spooky;
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(appRouterProvider),
      onGenerateTitle: (context) => context.tr.common.appName,
      // The spooky style is dark only, so the light/dark/system choice applies to the standard style.
      theme: spooky ? spookyTheme : lightTheme,
      darkTheme: spooky ? spookyTheme : darkTheme,
      themeMode: spooky ? ThemeMode.dark : themeModeOf(ref.watch(themeChoiceProvider)),
      locale: TranslationProvider.of(context).flutterLocale,
      supportedLocales: AppLocaleUtils.supportedLocales,
      localizationsDelegates: [...GlobalMaterialLocalizations.delegates, FirebaseUILocalizations.delegate],
      builder: (context, child) => UiStyleSaveFailureToast(
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: SpiderHost(
            child: Stack(
              children: [
                // The router (and its Navigator) is built either way, so the requested location is kept.
                if (loading) const LoadingPage() else ?child,
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 800),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [BrowserWarningBanner(), SemanticFallbackBanner(), UpdateBanner()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
