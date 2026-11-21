import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_ui_localizations/firebase_ui_localizations.dart';
import 'package:dwino_ai/features/auth/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Root widget. The router replaces `home` when the Route_Guard and path table land (task 7).
class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sign-out clean-up and the revoked-account check live for the whole app.
    ref.watch(authSessionWatcherProvider);
    return MaterialApp(
      onGenerateTitle: (context) => context.tr.common.appName,
      theme: lightTheme,
      darkTheme: darkTheme,
      locale: TranslationProvider.of(context).flutterLocale,
      supportedLocales: AppLocaleUtils.supportedLocales,
      localizationsDelegates: [
        ...GlobalMaterialLocalizations.delegates,
        FirebaseUILocalizations.delegate,
      ],
      home: const Scaffold(body: SizedBox.shrink()),
    );
  }
}
