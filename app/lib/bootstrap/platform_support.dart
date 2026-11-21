import 'package:flutter/foundation.dart';

/// Which Firebase products exist on the current platform.
abstract final class PlatformSupport {
  static bool get isWeb => kIsWeb;

  static bool get _isAppleOrAndroid =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static bool get appCheck => kIsWeb || _isAppleOrAndroid;
  static bool get analytics => kIsWeb || _isAppleOrAndroid;

  /// Crashlytics: Android, iOS and macOS only. On the web, errors go to the redacting logger.
  static bool get crashlytics => _isAppleOrAndroid;
}
