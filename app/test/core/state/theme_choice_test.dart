import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class _Profiles implements ProfileRepository {
  final updates = <ThemePreference>[];
  @override
  Future<void> update(
    String uid, {
    String? displayName,
    Uint8List? avatar,
    int? birthYear,
    int? birthMonth,
    String? locale,
    InferencePreference? inferencePreference,
    ThemePreference? themePreference,
    bool? onboardingComplete,
    String? lastActiveWorkspaceId,
  }) async {
    if (themePreference != null) updates.add(themePreference);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  setUpAll(loadAppFonts);

  Future<(ProviderContainer, _Profiles, SharedPreferences)> make({
    Map<String, Object> stored = const {},
    UserProfile? profile,
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();
    final profiles = _Profiles();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileRepositoryProvider.overrideWithValue(profiles),
        currentUidProvider.overrideWithValue(profile == null ? null : 'u1'),
        currentProfileProvider.overrideWith(
          (ref) => Stream.value(profile == null ? null : Current<UserProfile>(profile)),
        ),
      ],
    );
    addTearDown(container.dispose);
    // Let the profile stream deliver.
    container.listen(currentProfileProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    return (container, profiles, prefs);
  }

  test('defaults to system, and the device copy applies before a profile exists', () async {
    final (fresh, _, _) = await make();
    expect(fresh.read(themeChoiceProvider), ThemePreference.system);
    final (stored, _, _) = await make(stored: {ThemeChoice.key: 'dark'});
    expect(stored.read(themeChoiceProvider), ThemePreference.dark);
  });

  test('the profile wins over the device copy and refreshes it', () async {
    final (c, _, prefs) = await make(
      stored: {ThemeChoice.key: 'dark'},
      profile: const UserProfile(uid: 'u1', displayName: 'Ada', themePreference: ThemePreference.light),
    );
    expect(c.read(themeChoiceProvider), ThemePreference.light);
    expect(prefs.getString(ThemeChoice.key), 'light');
  });

  test('a choice is saved on the device and in the profile', () async {
    final (c, profiles, prefs) = await make(profile: const UserProfile(uid: 'u1', displayName: 'Ada'));
    await c.read(themeChoiceProvider.notifier).set(ThemePreference.dark);
    expect(c.read(themeChoiceProvider), ThemePreference.dark);
    expect(prefs.getString(ThemeChoice.key), 'dark');
    expect(profiles.updates, [ThemePreference.dark]);
  });

  test('signed out, a choice stays on the device only', () async {
    final (c, profiles, prefs) = await make();
    await c.read(themeChoiceProvider.notifier).set(ThemePreference.light);
    expect(prefs.getString(ThemeChoice.key), 'light');
    expect(profiles.updates, isEmpty);
  });

  testWidgets('the navigation button and the settings control change the theme', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentUidProvider.overrideWithValue(null),
          currentProfileProvider.overrideWith((ref) => Stream.value(null)),
        ],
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
