import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/session/processing/processing_intro_dialog.dart';
import 'package:dwino_ai/core/state/processing_preferences.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(
  Map<String, Object> stored, {
  String? uid = 'u1',
}) async {
  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      currentUidProvider.overrideWithValue(uid),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('automatic processing switch', () {
    test('is on by default and per user', () async {
      final c = await _container({autoProcessKey('other'): false});
      expect(c.read(autoProcessSessionsProvider), isTrue);
    });

    test('is stored for the signed-in user and read back', () async {
      final c = await _container({});
      await c.read(autoProcessSessionsProvider.notifier).set(false);
      expect(c.read(autoProcessSessionsProvider), isFalse);
      expect(
        c.read(sharedPreferencesProvider).getBool(autoProcessKey('u1')),
        isFalse,
      );

      final again = await _container({autoProcessKey('u1'): false});
      expect(again.read(autoProcessSessionsProvider), isFalse);
    });
  });

  group('ProcessingIntroDialog', () {
    for (final (name, theme) in [
      ('standard', lightTheme),
      ('spooky', spookyTheme),
    ]) {
      testWidgets(
        'explains processing and the switch, and completes when dismissed ($name)',
        (tester) async {
          var dismissed = false;
          await tester.pumpWidget(
            TranslationProvider(
              child: MaterialApp(
                theme: theme,
                locale: const Locale('en'),
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: Builder(
                  builder: (context) => TextButton(
                    onPressed: () =>
                        ProcessingIntroDialog.show(context)
                            .then((_) => dismissed = true),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pump(const Duration(seconds: 1));

          final t = AppLocale.en.translations.processingIntro;
          expect(find.text(t.title), findsOneWidget);
          expect(find.textContaining('searchable'), findsWidgets);
          expect(find.textContaining('Settings'), findsOneWidget);
          expect(dismissed, isFalse);

          await tester.tap(find.text(t.confirm));
          await tester.pump(const Duration(seconds: 1));
          expect(dismissed, isTrue);
          expect(find.text(t.title), findsNothing);
        },
      );
    }
  });
}
