import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  late Translations t;
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    t = LocaleSettings.instance.currentTranslations;
  });

  // Feature: dwino-ai-platform, Property 49: Plural and parameter rendering
  property('Feature: dwino-ai-platform, Property 49: Plural strings render the form the locale chooses', () {
    forAll(integer(min: 0, max: 5000000), (count) {
      final rendered = t.common.minutesAgo(count: count);
      // English plural rules: "one" for exactly 1, "other" for everything else (including 0).
      expect(rendered, count == 1 ? '$count minute ago' : '$count minutes ago');
      expect(rendered, contains('$count'));
    });
  });

  property('Feature: dwino-ai-platform, Property 49: Parameters appear exactly where their placeholder stands', () {
    forAll(string(maxLength: 60), (name) {
      expect(t.auth.welcomeBack(name: name), 'Welcome back, $name');
    });
  });

  test('all plural and parameter keys are reachable through the translation map', () {
    expect(t['common.minutesAgo'], isNotNull);
    expect(t.common.minutesAgo(count: 1), '1 minute ago');
    expect(t.common.minutesAgo(count: 2), '2 minutes ago');
  });
}
