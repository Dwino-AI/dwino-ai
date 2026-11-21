import 'package:dwino_ai/bootstrap/platform_support.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// reCAPTCHA Enterprise site key for the web build. It is a public identifier, passed with
/// `--dart-define=RECAPTCHA_SITE_KEY=...`.
const _recaptchaSiteKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');

/// Activates App Check. Must run before any other Firebase call. Returns whether it is active.
Future<bool> activateAppCheck(AppConfig config) async {
  if (!PlatformSupport.appCheck) {
    AppLog.info(LogCode.appCheckSkipped);
    return false;
  }
  final debug = config.appCheckMode == AppCheckMode.debug;
  WebProvider? webProvider;
  if (kIsWeb) {
    if (debug) {
      webProvider = WebDebugProvider();
    } else if (_recaptchaSiteKey.isEmpty) {
      AppLog.warning(LogCode.appCheckSkipped);
      return false;
    } else {
      webProvider = ReCaptchaEnterpriseProvider(_recaptchaSiteKey);
    }
  }
  try {
    await FirebaseAppCheck.instance.activate(
      providerWeb: webProvider,
      providerAndroid: debug ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
      providerApple: debug ? const AppleDebugProvider() : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
    AppLog.info(LogCode.appCheckActivated);
    return true;
  } catch (error, stack) {
    AppLog.error(LogCode.appCheckFailed, error: error, stackTrace: stack);
    return false;
  }
}
