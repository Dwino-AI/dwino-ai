import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<(ProviderContainer, SharedPreferences)> pump(
    WidgetTester tester,
    Widget child, {
    Map<String, Object> stored = const {},
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authSnapshotProvider.overrideWith((ref) => Stream.value(const AuthSnapshot.signedOut())),
      ],
    );
    addTearDown(container.dispose);
    // The look needs no account here: it is the device copy.
    container.listen(uiStyleChoiceProvider, (_, _) {});
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: testApp(child)));
    return (container, prefs);
  }

  final t = AppLocale.en.buildSync();

  SegmentedButton<ThemePreference> brightness(WidgetTester tester) =>
      tester.widget(find.byType(SegmentedButton<ThemePreference>));

  group('settings', () {
    testWidgets('has a Look section and a Brightness section', (tester) async {
      await pump(tester, const ThemeSwitcher());
      expect(find.text(t.uiStyle.title), findsOneWidget);
      expect(find.text(t.theme.brightness), findsOneWidget);
      expect(find.byType(SegmentedButton<UiStyle>), findsOneWidget);
      expect(find.byType(SegmentedButton<ThemePreference>), findsOneWidget);
    });

    testWidgets('Standard: the brightness options are enabled and the stored choice applies', (tester) async {
      final (container, prefs) = await pump(tester, const ThemeSwitcher(), stored: {'themePreference': 'dark'});
      expect(brightness(tester).onSelectionChanged, isNotNull);
      expect(brightness(tester).segments.every((s) => s.enabled), isTrue);
      expect(find.text(t.theme.alwaysDark), findsNothing);
      await tester.tap(find.text(t.theme.light));
      await tester.pumpAndSettle();
      expect(container.read(themeChoiceProvider), ThemePreference.light);
      expect(prefs.getString(ThemeChoice.key), 'light');
    });

    testWidgets('Spooky: the brightness options are visible but disabled, the choice is kept and a note explains', (
      tester,
    ) async {
      final (container, prefs) = await pump(
        tester,
        const ThemeSwitcher(),
        stored: {'uiStyle': 'spooky', 'themePreference': 'light'},
      );
      expect(container.read(uiStyleChoiceProvider), UiStyle.spooky);
      expect(find.text(t.theme.light), findsOneWidget);
      expect(find.text(t.theme.dark), findsOneWidget);
      expect(find.text(t.theme.system), findsOneWidget);
      expect(brightness(tester).onSelectionChanged, isNull);
      expect(brightness(tester).segments.every((s) => !s.enabled), isTrue);
      expect(brightness(tester).selected, {ThemePreference.light}, reason: 'the stored choice stays marked');
      expect(find.text(t.theme.alwaysDark), findsOneWidget);
      await tester.tap(find.text(t.theme.dark), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(prefs.getString(ThemeChoice.key), 'light', reason: 'a disabled option changes nothing');
    });

    testWidgets('switching back to Standard enables the options again without a restart', (tester) async {
      final (container, _) = await pump(
        tester,
        const ThemeSwitcher(),
        stored: {'uiStyle': 'spooky', 'themePreference': 'dark'},
      );
      expect(brightness(tester).onSelectionChanged, isNull);
      await tester.tap(find.text(t.uiStyle.standard));
      await tester.pumpAndSettle();
      expect(container.read(uiStyleChoiceProvider), UiStyle.standard);
      expect(brightness(tester).onSelectionChanged, isNotNull);
      expect(brightness(tester).selected, {ThemePreference.dark}, reason: 'the stored choice applies again');
      expect(find.text(t.theme.alwaysDark), findsNothing);
    });
  });

  group('theme switcher overlay', () {
    testWidgets('has the Look and Brightness sections', (tester) async {
      await pump(tester, const SizedBox(width: 200, child: NavigationThemeButton()));
      await tester.tap(find.byTooltip(t.theme.title));
      await tester.pumpAndSettle();
      expect(find.text(t.uiStyle.title), findsOneWidget);
      expect(find.text(t.uiStyle.standard), findsOneWidget);
      expect(find.text(t.uiStyle.spooky), findsOneWidget);
      expect(find.text(t.theme.brightness), findsOneWidget);
    });

    MenuItemButton item(WidgetTester tester, String label) =>
        tester.widget(find.ancestor(of: find.textContaining(label), matching: find.byType(MenuItemButton)).first);

    testWidgets('Standard: brightness items are enabled; choosing Spooky disables them', (tester) async {
      final (container, _) = await pump(tester, const SizedBox(width: 200, child: NavigationThemeButton()));
      await tester.tap(find.byTooltip(t.theme.title));
      await tester.pumpAndSettle();
      expect(item(tester, t.theme.dark).onPressed, isNotNull);
      await tester.tap(find.text(t.uiStyle.spooky));
      await tester.pumpAndSettle();
      expect(container.read(uiStyleChoiceProvider), UiStyle.spooky);

      await tester.tap(find.byTooltip(t.theme.title));
      await tester.pumpAndSettle();
      for (final label in [t.theme.dark, t.theme.light, t.theme.system]) {
        expect(item(tester, label).onPressed, isNull, reason: label);
      }
      expect(find.text(t.theme.alwaysDark), findsOneWidget);
    });

    testWidgets('Spooky: the Look items stay enabled so the user can go back', (tester) async {
      await pump(tester, const SizedBox(width: 200, child: NavigationThemeButton()), stored: {'uiStyle': 'spooky'});
      await tester.tap(find.byTooltip(t.theme.title));
      await tester.pumpAndSettle();
      expect(item(tester, t.uiStyle.standard).onPressed, isNotNull);
      expect(item(tester, t.uiStyle.spooky).onPressed, isNotNull);
    });
  });
}
