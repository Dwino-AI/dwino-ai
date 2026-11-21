import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/app.dart';
import 'package:dwino_ai/bootstrap/app_check.dart';
import 'package:dwino_ai/bootstrap/consent_storage.dart';
import 'package:dwino_ai/bootstrap/telemetry.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/constants.dart';
import 'package:dwino_ai/core/env.dart';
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
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  GoRouter.optionURLReflectsImperativeAPIs = true;

  AppLog.init(config.logLevel);
  AppLog.info(LogCode.bootstrapStart);
  installErrorHooks();

  await Firebase.initializeApp(options: firebaseOptions);
  final appCheckActive = await activateAppCheck(config);

  final consent = (await ConsentStorage.open()).read();
  await configureTelemetry(CollectionPolicy.resolve(config, consent));

  _configureFirestore(config);
  FirebaseUIAuth.configureProviders(authProviders, app: FirebaseAuth.instance.app);
  LocaleSettings.useDeviceLocaleSync();

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        bootstrapStateProvider.overrideWithValue(BootstrapState(appCheckActive: appCheckActive)),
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
  });
}

/// Persistent cache of 100 MB on native platforms; multi-tab persistence on web (the SDK falls back to memory
/// when the browser cannot persist). Must run before the first Firestore operation.
void _configureFirestore(AppConfig config) {
  final db = FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: config.firestoreDatabaseId);
  db.settings = Settings(
    persistenceEnabled: true,
    cacheSizeBytes: kFirestoreCacheBytes,
    webPersistentTabManager: kIsWeb ? const WebPersistentMultipleTabManager() : null,
  );
}
