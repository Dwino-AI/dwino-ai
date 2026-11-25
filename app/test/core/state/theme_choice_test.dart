import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<(ProviderContainer, SharedPreferences)> make([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(container.dispose);
    return (container, prefs);
  }

  test('defaults to system and reads the stored choice', () async {
    expect((await make()).$1.read(themeChoiceProvider), ThemePreference.system);
    expect((await make({ThemeChoice.key: 'dark'})).$1.read(themeChoiceProvider), ThemePreference.dark);
    expect((await make({ThemeChoice.key: 'neon'})).$1.read(themeChoiceProvider), ThemePreference.system);
  });

  test('a choice is kept on the device under a key that sign-out does not clear', () async {
    final (c, prefs) = await make();
    await c.read(themeChoiceProvider.notifier).set(ThemePreference.light);
    expect(c.read(themeChoiceProvider), ThemePreference.light);
    expect(prefs.getString(ThemeChoice.key), 'light');
    expect(ThemeChoice.key.startsWith('user.'), isFalse);
  });

  test('theme modes', () {
    expect(themeModeOf(ThemePreference.light), ThemeMode.light);
    expect(themeModeOf(ThemePreference.dark), ThemeMode.dark);
    expect(themeModeOf(ThemePreference.system), ThemeMode.system);
  });

  testWidgets('the navigation button and the settings control change the theme', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: testApp(
          const Column(
            children: [
              SizedBox(width: 200, child: NavigationThemeButton()),
              ThemeSetting(),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark').first);
    await tester.pumpAndSettle();
    expect(prefs.getString(ThemeChoice.key), 'dark');
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(prefs.getString(ThemeChoice.key), 'light');
    expect(tester.takeException(), isNull);
  });
}
