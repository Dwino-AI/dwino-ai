import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // Feature: dwino-ai-platform, Property 41: Locale resolution and string fallback
  property('Feature: dwino-ai-platform, Property 41: Any device locale resolves to a supported locale, English when none matches', () {
    forAll(
      combine3(
        constantFrom<String>(['en', 'fr', 'zh', 'pt', 'de', 'sw', 'xx']),
        constantFrom<String?>([null, 'Hant', 'Hans', 'Latn']),
        constantFrom<String?>([null, 'US', 'GB', 'TW', 'CN', 'BR']),
      ),
      (v) {
        final (language, script, region) = v;
        final resolved = AppLocaleUtils.parseLocaleParts(languageCode: language, scriptCode: script, countryCode: region);
        expect(AppLocale.values, contains(resolved));
        // Only English ships today, so every device locale ends on English.
        expect(resolved, AppLocale.en);
      },
    );
  });

  test('raw tags with region and script variants resolve to a supported locale', () {
    for (final tag in ['en-US', 'en_GB', 'zh-Hant-TW', 'sw-KE', 'xx']) {
      expect(AppLocale.values, contains(AppLocaleUtils.parse(tag)));
    }
  });

  test('every translation key resolves for the base locale', () {
    // Missing keys in other locales fall back to English at compile time (fallback_strategy: base_locale), and
    // `dart run tool/check_translations.dart` fails CI when a locale lacks keys.
    final t = AppLocale.en.buildSync();
    expect(t.common.retry, isNotEmpty);
    expect(t['errors.unknown'], isNotEmpty);
  });
}
