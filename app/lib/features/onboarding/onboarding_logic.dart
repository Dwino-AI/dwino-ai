// Pure onboarding rules: no Flutter or Firebase imports, so they are unit testable.
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// Display name limits (Requirement 4.4).
const int kDisplayNameMaxLength = 80;

/// Removes control characters and keeps everything else as entered (Requirement 4.9).
String sanitizeDisplayName(String input) => input.replaceAll(RegExp(r'\p{Cc}', unicode: true), '');

/// Whether a sanitized display name is acceptable: 1 to 80 characters, not only spaces.
bool isValidDisplayName(String name) => name.trim().isNotEmpty && name.length <= kDisplayNameMaxLength;

/// The youngest age the birth year allows (the birthday may still be ahead this year), as Requirement 5.2 asks.
int youngestAge(int birthYear, int currentYear) => currentYear - birthYear - 1;

enum AgeBand {
  /// Below the Minimum_Age: no account (Requirement 5.3).
  belowMinimum,

  /// At or above the Minimum_Age and below the Consent_Age: parental consent needed (Requirement 5.4).
  minor,
  adult,
}

AgeBand ageBand(int birthYear, int currentYear, ConsentConfig config) {
  final age = youngestAge(birthYear, currentYear);
  if (age < config.minimumAge) return AgeBand.belowMinimum;
  if (age < config.consentAge) return AgeBand.minor;
  return AgeBand.adult;
}

/// Birth years the picker offers: from 100 years ago up to the youngest year that can pass the Minimum_Age check
/// plus one (so a too-young user can still say so and see the age message).
List<int> selectableBirthYears(int currentYear, ConsentConfig config) => [
  for (var y = currentYear - config.minimumAge; y >= currentYear - 100; y--) y,
];

/// The newest record of [type] that is not withdrawn.
ConsentRecord? latestConsent(List<ConsentRecord> records, ConsentType type) {
  ConsentRecord? best;
  for (final r in records) {
    if (r.type != type || r.withdrawnAt != null) continue;
    final a = r.grantedAt, b = best?.grantedAt;
    // A pending server timestamp (null) is the newest write.
    if (best == null || a == null || (b != null && a.isAfter(b))) best = r;
  }
  return best;
}

/// The consent facts the Route_Guard, telemetry and credit requests use.
class ConsentState {
  final bool termsCurrent;
  final bool privacyCurrent;
  final bool parentalConsent;

  /// The usage analytics choice: null when not decided.
  final bool? analytics;

  /// The crash report choice, decided separately: null when not decided.
  final bool? crashReports;
  const ConsentState({
    required this.termsCurrent,
    required this.privacyCurrent,
    required this.parentalConsent,
    required this.analytics,
    this.crashReports,
  });
  factory ConsentState.from(List<ConsentRecord> records, ConsentConfig config) {
    // Granted while an unwithdrawn record exists, refused when only withdrawn ones exist, undecided without any.
    bool? choice(ConsentType type) => records.any((r) => r.type == type) ? latestConsent(records, type) != null : null;
    return ConsentState(
      termsCurrent: latestConsent(records, ConsentType.terms)?.version == config.termsVersion,
      privacyCurrent: latestConsent(records, ConsentType.privacy)?.version == config.privacyVersion,
      parentalConsent: latestConsent(records, ConsentType.parental) != null,
      analytics: choice(ConsentType.analytics),
      crashReports: choice(ConsentType.crashReports),
    );
  }

  /// A newer terms or privacy version needs acceptance before any other protected route (Requirement 4.6).
  bool get legalCurrent => termsCurrent && privacyCurrent;
}

/// Whether a user of [band] may use the Tutor, Companion_Tools, analytics and credit requests.
bool minorBlocked(AgeBand band, ConsentState consent) => band == AgeBand.minor && !consent.parentalConsent;

enum OnboardingStep { profile, preferences, consent }

/// What the user entered so far. Persisted locally so a restart resumes at the first incomplete step.
class OnboardingDraft {
  final String displayName;
  final int? birthYear;
  final InferencePreference inferencePreference;
  final String? locale;

  /// The user confirmed the preferences step.
  final bool preferencesDone;
  final bool legalAccepted;
  final bool? analytics;
  final bool? crashReports;
  final String guardianName;
  final String guardianEmail;
  final bool guardianConfirmed;

  const OnboardingDraft({
    this.displayName = '',
    this.birthYear,
    this.inferencePreference = InferencePreference.cloudOnly,
    this.locale,
    this.preferencesDone = false,
    this.legalAccepted = false,
    this.analytics,
    this.crashReports,
    this.guardianName = '',
    this.guardianEmail = '',
    this.guardianConfirmed = false,
  });

  OnboardingDraft copyWith({
    String? displayName,
    int? birthYear,
    InferencePreference? inferencePreference,
    String? locale,
    bool? preferencesDone,
    bool? legalAccepted,
    bool? analytics,
    bool? crashReports,
    String? guardianName,
    String? guardianEmail,
    bool? guardianConfirmed,
  }) => OnboardingDraft(
    displayName: displayName ?? this.displayName,
    birthYear: birthYear ?? this.birthYear,
    inferencePreference: inferencePreference ?? this.inferencePreference,
    locale: locale ?? this.locale,
    preferencesDone: preferencesDone ?? this.preferencesDone,
    legalAccepted: legalAccepted ?? this.legalAccepted,
    analytics: analytics ?? this.analytics,
    crashReports: crashReports ?? this.crashReports,
    guardianName: guardianName ?? this.guardianName,
    guardianEmail: guardianEmail ?? this.guardianEmail,
    guardianConfirmed: guardianConfirmed ?? this.guardianConfirmed,
  );

  /// Both telemetry choices are made.
  bool get telemetryDecided => analytics != null && crashReports != null;

  bool get profileDone => isValidDisplayName(displayName) && birthYear != null;

  /// The first step that still needs input. The consent step is last and stays current until completion.
  OnboardingStep get firstIncomplete {
    if (!profileDone) return OnboardingStep.profile;
    if (!preferencesDone) return OnboardingStep.preferences;
    return OnboardingStep.consent;
  }

  /// Guardian details are complete when both fields are filled and the guardian confirmed.
  bool get guardianComplete => guardianConfirmed && guardianName.trim().isNotEmpty && isPlausibleEmail(guardianEmail);

  Map<String, Object?> toJson() => {
    'displayName': displayName,
    'birthYear': birthYear,
    'inferencePreference': wireName(inferencePreference),
    'locale': locale,
    'preferencesDone': preferencesDone,
    'legalAccepted': legalAccepted,
    'analytics': analytics,
    'crashReports': crashReports,
    'guardianName': guardianName,
    'guardianEmail': guardianEmail,
    'guardianConfirmed': guardianConfirmed,
  };

  /// Tolerant: a malformed or older draft yields defaults for the fields it cannot read.
  factory OnboardingDraft.fromJson(Map<String, Object?> json) {
    T? read<T>(String key) => json[key] is T ? json[key] as T : null;
    final pref = read<String>('inferencePreference');
    return OnboardingDraft(
      displayName: read<String>('displayName') ?? '',
      birthYear: read<int>('birthYear'),
      inferencePreference: InferencePreference.values.firstWhere(
        (p) => wireName(p) == pref && p != InferencePreference.unknown,
        orElse: () => InferencePreference.cloudOnly,
      ),
      locale: read<String>('locale'),
      preferencesDone: read<bool>('preferencesDone') ?? false,
      legalAccepted: read<bool>('legalAccepted') ?? false,
      analytics: read<bool>('analytics'),
      crashReports: read<bool>('crashReports'),
      guardianName: read<String>('guardianName') ?? '',
      guardianEmail: read<String>('guardianEmail') ?? '',
      guardianConfirmed: read<bool>('guardianConfirmed') ?? false,
    );
  }
}

/// A light shape check; the address is not verified.
bool isPlausibleEmail(String value) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim());
