import 'dart:convert';

import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/age/age_providers.dart';
import 'package:dwino_ai/core/config/collection_policy.dart' show StoredConsent;
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/onboarding/onboarding_controller.g.dart';

/// Holds the onboarding draft of the signed-in user, persists it after every change and writes the result.
@riverpod
class OnboardingController extends _$OnboardingController {
  String get _uid => ref.read(currentUidProvider)!;
  String get _key => userScopedKey('onboarding.$_uid');

  @override
  OnboardingDraft build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const OnboardingDraft();
    final raw = ref.read(sharedPreferencesProvider).getString(userScopedKey('onboarding.$uid'));
    if (raw == null) return const OnboardingDraft();
    try {
      return OnboardingDraft.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on FormatException {
      return const OnboardingDraft();
    } on TypeError {
      return const OnboardingDraft();
    }
  }

  void update(OnboardingDraft Function(OnboardingDraft draft) change) {
    state = change(state);
    ref.read(sharedPreferencesProvider).setString(_key, jsonEncode(state.toJson()));
  }

  AgeBand? get band {
    final year = state.birthYear;
    final month = state.birthMonth;
    if (year == null || month == null) return null;
    return ageBand(
      birthYear: year,
      birthMonth: month,
      now: ref.read(ageClockProvider)(),
      config: ref.read(consentConfigProvider),
    );
  }

  /// Writes the consent records, the User_Profile and the Personal_Workspace, in that order (the rules check that
  /// onboarding is complete before the workspace batch). Safe to run again after a failure. For a user who only
  /// has to accept a newer terms or privacy version, only the consent records are written.
  Future<void> complete() async {
    final uid = _uid;
    final draft = state;
    final config = ref.read(consentConfigProvider);
    final profiles = ref.read(profileRepositoryProvider);
    final existing = (await profiles.get(uid, fromServer: true))?.valueOrNull;
    // Use the stored pair when both fields are stored, else the draft pair.
    final storedPair = existing?.birthYear != null && existing?.birthMonth != null;
    final birthYear = storedPair ? existing!.birthYear! : draft.birthYear!;
    final birthMonth = storedPair ? existing!.birthMonth! : draft.birthMonth!;
    final userBand = ageBand(
      birthYear: birthYear,
      birthMonth: birthMonth,
      now: ref.read(ageClockProvider)(),
      config: config,
    );
    if (userBand == AgeBand.belowMinimum) throw StateError('below minimum age');

    final consents = ConsentState.from(await profiles.consents(uid), config);
    if (!consents.termsCurrent) {
      await profiles.addConsent(uid, ConsentRecord(id: '', type: ConsentType.terms, version: config.termsVersion));
    }
    if (!consents.privacyCurrent) {
      await profiles.addConsent(uid, ConsentRecord(id: '', type: ConsentType.privacy, version: config.privacyVersion));
    }
    final parental = consents.parentalConsent || (userBand == AgeBand.minor && draft.guardianComplete);
    if (userBand == AgeBand.minor && !consents.parentalConsent && draft.guardianComplete) {
      await addParentalConsent(guardianName: draft.guardianName, guardianEmail: draft.guardianEmail, uid: uid);
    }
    final analytics = draft.analytics;
    final crashReports = draft.crashReports;
    // Each telemetry channel has its own record; a refusal writes nothing (no record means not granted).
    if (analytics == true && consents.analytics != true) {
      await profiles.addConsent(
        uid,
        ConsentRecord(id: '', type: ConsentType.analytics, version: config.privacyVersion),
      );
    }
    if (crashReports == true && consents.crashReports != true) {
      await profiles.addConsent(
        uid,
        ConsentRecord(id: '', type: ConsentType.crashReports, version: config.privacyVersion),
      );
    }
    // Collection stays off for a minor until a parent consents (Requirement 5.6).
    await ref
        .read(telemetryConsentProvider.notifier)
        .apply(
          StoredConsent(
            analytics: analytics,
            crashReports: crashReports,
            blockedForMinor: userBand == AgeBand.minor && !parental,
          ),
        );

    final name = sanitizeDisplayName(draft.displayName);
    // The look chosen before the profile existed is written with it; the profile is the account copy from then on.
    final pendingStyle = ref.read(pendingUiStyleProvider);
    if (existing == null) {
      await profiles.create(
        UserProfile(
          uid: uid,
          displayName: name,
          birthYear: birthYear,
          birthMonth: birthMonth,
          locale: draft.locale,
          inferencePreference: draft.inferencePreference,
          uiStyle: pendingStyle,
          onboardingComplete: true,
        ),
      );
    } else if (!existing.onboardingComplete) {
      await profiles.update(
        uid,
        displayName: name,
        birthYear: existing.birthYear == null ? birthYear : null,
        birthMonth: existing.birthMonth == null ? birthMonth : null,
        locale: draft.locale,
        inferencePreference: draft.inferencePreference,
        onboardingComplete: true,
      );
    }
    await ref.read(workspaceRepositoryProvider).ensurePersonalWorkspace(uid, name: existing?.displayName ?? name);
    await ref.read(sharedPreferencesProvider).remove(_key);
    ref.read(pendingUiStyleProvider.notifier).clear();
    ref.invalidate(currentConsentsProvider);
  }

  /// Records parental consent (also offered later, from settings). Collection may then follow the analytics choice.
  Future<void> addParentalConsent({required String guardianName, required String guardianEmail, String? uid}) async {
    final config = ref.read(consentConfigProvider);
    await ref
        .read(profileRepositoryProvider)
        .addConsent(
          uid ?? _uid,
          ConsentRecord(
            id: '',
            type: ConsentType.parental,
            version: config.termsVersion,
            grantedBy: GrantedBy.parent,
            guardianName: guardianName.trim(),
            guardianEmail: guardianEmail.trim(),
          ),
        );
    final telemetry = ref.read(telemetryConsentProvider);
    await ref.read(telemetryConsentProvider.notifier).apply(telemetry.copyWith(blockedForMinor: false));
    ref.invalidate(currentConsentsProvider);
  }
}
