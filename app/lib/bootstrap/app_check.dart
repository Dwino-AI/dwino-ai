import 'package:dwino_ai/bootstrap/platform_support.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:dwino_ai/core/env.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Activates App Check. Must run before any other Firebase call. Returns whether it is active.
Future<bool> activateAppCheck(AppConfig config) async {
  if (!PlatformSupport.appCheck) {
    AppLog.info(LogCode.appCheckSkipped);
    return false;
  }
  final debug = config.useAppCheckDebugProvider;
  final debugToken = Env.appCheckDebugToken;
  WebProvider? webProvider;
  if (kIsWeb) {
    final siteKey = Env.recaptchaSiteKey;
    if (debug) {
      webProvider = WebDebugProvider(debugToken: debugToken);
    } else if (siteKey == null || siteKey.isEmpty) {
      AppLog.warning(LogCode.appCheckSkipped);
      return false;
    } else {
      webProvider = ReCaptchaEnterpriseProvider(siteKey);
    }
  }
  try {
    await FirebaseAppCheck.instance.activate(
      providerWeb: webProvider,
      providerAndroid: debug ? AndroidDebugProvider(debugToken: debugToken) : const AndroidPlayIntegrityProvider(),
      providerApple: debug ? AppleDebugProvider(debugToken: debugToken) : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
    AppLog.info(LogCode.appCheckActivated);
    return true;
  } catch (error, stack) {
    AppLog.error(LogCode.appCheckFailed, error: error, stackTrace: stack);
    return false;
  }
}
