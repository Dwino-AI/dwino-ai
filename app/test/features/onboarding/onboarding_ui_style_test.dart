import 'package:dwino_ai/core/age/age_providers.dart';
import 'package:dwino_ai/core/config/collection_policy.dart' show StoredConsent;
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/data/repositories/workspace_repository.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show ConsentConfig;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/onboarding/onboarding_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Profiles implements ProfileRepository {
  UserProfile? created;

  @override
  Future<Versioned<UserProfile>?> get(String uid, {bool fromServer = false}) async => null;

  @override
  Stream<Versioned<UserProfile>?> watch(String uid) => Stream.value(null);

  @override
  Future<List<ConsentRecord>> consents(String uid) async => const [];

  @override
  Future<String> addConsent(String uid, ConsentRecord record) async => 'c1';

  @override
  Future<void> create(UserProfile profile) async => created = profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Workspaces implements WorkspaceRepository {
  @override
  Future<void> ensurePersonalWorkspace(String uid, {required String name}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Telemetry extends TelemetryConsent {
  @override
  Future<void> apply(StoredConsent consent) async => state = consent;
}

void main() {
  test('the look chosen before the profile exists is written with the profile when onboarding completes', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final profiles = _Profiles();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentUidProvider.overrideWithValue('u1'),
        currentProfileProvider.overrideWith((ref) => Stream.value(null)),
        profileRepositoryProvider.overrideWithValue(profiles),
        workspaceRepositoryProvider.overrideWithValue(_Workspaces()),
        telemetryConsentProvider.overrideWith(_Telemetry.new),
        consentConfigProvider.overrideWithValue(
          const ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: '1', privacyVersion: '1'),
        ),
        ageClockProvider.overrideWithValue(() => DateTime(2026, 11, 27)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(uiStyleChoiceProvider, (_, _) {});
    container.listen(onboardingControllerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    // Onboarding starts in Standard even though nothing else is known.
    expect(container.read(uiStyleChoiceProvider), UiStyle.standard);

    container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
    container
        .read(onboardingControllerProvider.notifier)
        .update(
          (d) => d.copyWith(
            displayName: 'Ada',
            birthYear: 1990,
            birthMonth: 6,
            legalAccepted: true,
            analytics: false,
            crashReports: false,
          ),
        );
    await container.read(onboardingControllerProvider.notifier).complete();

    expect(profiles.created?.uiStyle, UiStyle.spooky);
    expect(container.read(pendingUiStyleProvider), UiStyle.standard, reason: 'cleared once it is in the profile');
  });

  test('a user who never picked a look is saved as Standard', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final profiles = _Profiles();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentUidProvider.overrideWithValue('u1'),
        currentProfileProvider.overrideWith((ref) => Stream.value(null)),
        profileRepositoryProvider.overrideWithValue(profiles),
        workspaceRepositoryProvider.overrideWithValue(_Workspaces()),
        telemetryConsentProvider.overrideWith(_Telemetry.new),
        consentConfigProvider.overrideWithValue(
          const ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: '1', privacyVersion: '1'),
        ),
        ageClockProvider.overrideWithValue(() => DateTime(2026, 11, 27)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(onboardingControllerProvider, (_, _) {});
    container
        .read(onboardingControllerProvider.notifier)
        .update(
          (d) => d.copyWith(
            displayName: 'Ada',
            birthYear: 1990,
            birthMonth: 6,
            legalAccepted: true,
            analytics: false,
            crashReports: false,
          ),
        );
    await container.read(onboardingControllerProvider.notifier).complete();
    expect(profiles.created?.uiStyle, UiStyle.standard);
  });
}
