import 'dart:io';

import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

bool _fontsLoaded = false;

/// Loads the app font so goldens and text metrics match the real app.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  final loader = FontLoader('GoogleSansFlex');
  for (final name in ['Regular', 'Medium', 'SemiBold']) {
    final bytes = await File('assets/fonts/GoogleSansFlex-$name.ttf').readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  // The gothic face of the spooky style (variable weight).
  final gothic = FontLoader('GrenzeGotisch')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/GrenzeGotisch.ttf').readAsBytesSync())));
  await gothic.load();

  // Material icons are not bundled in the test environment; load them from the SDK so goldens show real glyphs.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await iconLoader.load();
    }
  }
  _fontsLoaded = true;
}

/// Wraps [child] in the app theme, Slang translations and localization delegates.
Widget testApp(Widget child, {Brightness brightness = Brightness.light, double textScale = 1.0}) {
  return TranslationProvider(
    child: Builder(
      builder: (context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.light ? lightTheme : darkTheme,
        locale: const Locale('en'),
        supportedLocales: AppLocaleUtils.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
}

/// Sets the logical window size for a test and restores it afterwards.
void setWindow(WidgetTester tester, Size size, {double dpr = 1.0}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = size * dpr;
  addTearDown(tester.view.reset);
}
