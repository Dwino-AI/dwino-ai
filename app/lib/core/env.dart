import 'package:envied/envied.dart';

part '../generated/core/env.g.dart';

enum AppEnv { dev, staging, production }

/// Secrets, keys and the environment name, read from one git-ignored `.env.*` file through envied with obfuscation.
///
/// Only one file is compiled into a build. It defaults to `.env.dev`; other builds override the path:
/// `dart run build_runner build --define=envied_generator:envied=path=.env.production`
/// (use `.env.staging` for staging), then build the matching entry point.
@Envied(path: '.env.dev', obfuscate: true, requireEnvFile: true)
abstract class Env {
  @EnviedField(varName: 'ENV')
  static final String _env = _Env._env;

  /// OAuth client id used by Google sign-in.
  @EnviedField(varName: 'GOOGLE_OAUTH_CLIENT_ID')
  static final String googleOauthClientId = _Env.googleOauthClientId;

  /// Token registered in the Firebase console for the App Check debug provider. Dev and staging files only;
  /// production never uses the debug provider.
  @EnviedField(varName: 'APP_CHECK_DEBUG_TOKEN', optional: true)
  static final String? appCheckDebugToken = _Env.appCheckDebugToken;

  /// reCAPTCHA Enterprise site key for the web App Check provider. Present in the production file only.
  @EnviedField(varName: 'RECAPTCHA_SITE_KEY', optional: true)
  static final String? recaptchaSiteKey = _Env.recaptchaSiteKey;

  static final AppEnv currentEnv = AppEnv.values.byName(_env);

  static bool get isDev => currentEnv == AppEnv.dev;
  static bool get isStaging => currentEnv == AppEnv.staging;
  static bool get isProduction => currentEnv == AppEnv.production;
}
