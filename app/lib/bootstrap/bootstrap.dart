import 'dart:async';

import 'package:dwino_ai/core/services/networking/http_client/http_client.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder_factory.dart' show cleanTurnEncodingFiles;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/core/utils/web_runtimes.dart';
import 'package:dwino_ai/bootstrap/app_check.dart';
import 'package:dwino_ai/bootstrap/consent_storage.dart';
import 'package:dwino_ai/bootstrap/telemetry.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/probes/platform_probes.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/constants.dart';
import 'package:dwino_ai/core/env.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/auth/auth_error_categories.dart';
import 'package:dwino_ai/core/remote_config/default_config.dart';
import 'package:dwino_ai/core/remote_config/firebase_config_repository.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart' show usePathUrlStrategy;
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single startup path shared by every flavor entry point.
///
/// Order matters: App Check is activated before any other Firebase call, telemetry collection is set from the
/// flavor default and the stored consent (never the other way round), and the first frame renders from cached state
/// with no network call.
Future<void> bootstrap({
  required AppEnv expectedEnv,
  required FirebaseOptions firebaseOptions,
  required List<AuthProvider> authProviders,
}) async {
  // Each entry point is tied to its Firebase project. Refuse to start when the compiled .env file is another one.
  if (Env.currentEnv != expectedEnv) {
    throw StateError('Built with the ${Env.currentEnv.name} env file but started the ${expectedEnv.name} entry point');
  }
  final config = AppConfig.current();
  usePathUrlStrategy(); // Removes the # prefix from URLs on web.
  configureWebRuntimes(); // MediaPipe's browser runtime: its CDN, or web/mediapipe/ with LOCAL_WEB_RUNTIMES.
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  GoRouter.optionURLReflectsImperativeAPIs = true;

  AppLog.init(config.logLevel);
  AppLog.info(LogCode.bootstrapStart);
  installErrorHooks();

  await Firebase.initializeApp(options: firebaseOptions);
  final appCheckActive = await activateAppCheck(config);

  final prefs = await SharedPreferences.getInstance();
  final consent = ConsentStorage(prefs).read();
  installTelemetry();
  // The analytics kill switch is applied once Remote_Config is read (TelemetrySync); until then the consent decides.
  await configureTelemetry(CollectionPolicy.resolve(config, consent));

  _configureFirestore(config);

  // Remote_Config starts from the values cached on the device (no network call); the fetch runs after the first frame.
  final settingsService = RemoteSettingsService(
    repository: FirebaseConfigRepository(),
    store: PreferencesLastValidStore(prefs),
    defaults: DefaultConfig.parse(await rootBundle.loadString(DefaultConfig.assetPath)),
    minFetchInterval: config.remoteConfigMinFetchInterval,
  );
  await settingsService.initialize();

  FirebaseUIAuth.configureProviders(authProviders, app: FirebaseAuth.instance.app);
  // Sign-in errors show our category messages instead of the raw Firebase text (Requirement 1.8).
  ErrorText.localizeError = (context, e) => AuthError(categorizeAuthCode(e.code)).message(context.tr);
  LocaleSettings.useDeviceLocaleSync();

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        bootstrapStateProvider.overrideWithValue(BootstrapState(appCheckActive: appCheckActive)),
        remoteSettingsServiceProvider.overrideWithValue(settingsService),
        sharedPreferencesProvider.overrideWithValue(prefs),
        probeRunnerProvider.overrideWithValue(runPlatformProbes),
      ],
      child: TranslationProvider(child: const MainApp()),
    ),
  );
  // Remove the splash once the first frame is on screen. Everything that needs the network starts after it.
  binding.addPostFrameCallback((_) {
    FlutterNativeSplash.remove();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Restore the system UI mode that the splash screen changed.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    }
    AppLog.info(LogCode.bootstrapDone);
    settingsService.fetch(force: true);
    settingsService.listenForUpdates();
    AppLifecycleListener(onResume: settingsService.onForeground);
    // Encode files left by a turn that was interrupted by a crash or kill (Requirement 23.8).
    unawaited(cleanTurnEncodingFiles());
  });
}

/// Persistent cache of 100 MB on native platforms; the SDK's built-in persistent cache with multi-tab coordination on
/// web, with no probe and no memory cache. A Firestore failure goes through normal error handling and logging. Must
/// run before the first Firestore operation.
void _configureFirestore(AppConfig config) {
  final db = FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: config.firestoreDatabaseId);
  db.settings = Settings(
    persistenceEnabled: true,
    cacheSizeBytes: kFirestoreCacheBytes,
    webPersistentTabManager: kIsWeb ? const WebPersistentMultipleTabManager() : null,
  );
}
