import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:dwino_ai/core/utils/breakpoints.dart';

extension ContextExtensions on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Future<T?> pushPage<T>(Widget page) {
    return Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => page));
  }

  double widgetScaleFactor({double step = 0.1}) {
    final breakpoint = Breakpoint.activeBreakpointIn(this, [
      Breakpoints.small,
      Breakpoints.medium,
      Breakpoints.mediumLarge,
      Breakpoints.large,
      Breakpoints.extraLarge,
    ]);

    return switch (breakpoint) {
      Breakpoints.small => 1,
      Breakpoints.medium => 1 + step,
      Breakpoints.mediumLarge => 1 + step * 2,
      Breakpoints.large => 1 + step * 3,
      Breakpoints.extraLarge => 1 + step * 4,
      _ => 1,
    };
  }

  bool get isSmallScreen => Breakpoints.small.isActive(this);

  bool get isMediumScreen => Breakpoints.medium.isActive(this);

  bool get isMediumLargeScreenAndUp => Breakpoints.mediumLargeAndUp.isActive(this);

  bool get isLargeScreenAndUp => Breakpoints.largeAndUp.isActive(this);

  bool get isExtraLargeScreen => Breakpoints.extraLarge.isActive(this);

  /// Mobile device, could be on web or native app
  bool get isMobile =>
      {TargetPlatform.android, TargetPlatform.fuchsia, TargetPlatform.iOS}.contains(Theme.of(this).platform);

  /// Non-web native mobile app
  bool get isMobileApp => isMobile && !kIsWeb;

  bool get isApple => {TargetPlatform.iOS, TargetPlatform.macOS}.contains(Theme.of(this).platform);

  bool get isAndroid => Theme.of(this).platform == TargetPlatform.android;
  bool get isIos => Theme.of(this).platform == TargetPlatform.iOS;
}
