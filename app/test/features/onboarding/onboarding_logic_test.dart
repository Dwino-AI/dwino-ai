import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _cfg = ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: '2026-01', privacyVersion: '2026-01');

ConsentRecord _r(ConsentType type, String version, {int at = 1, bool withdrawn = false}) => ConsentRecord(
  id: '$type$at',
  type: type,
  version: version,
  grantedAt: DateTime.utc(2026, 1, at),
  withdrawnAt: withdrawn ? DateTime.utc(2026, 2) : null,
);

void main() {
  property('age is computed conservatively and bands follow the configured ages', () {
    forAll(combine2(integer(min: 1900, max: 2026), integer(min: 2026, max: 2100)), (v) {
      final (birth, now) = v;
      final age = youngestAge(birth, now);
      expect(age, now - birth - 1);
      final band = ageBand(birth, now, _cfg);
      expect(band, age < 13 ? AgeBand.belowMinimum : (age < 16 ? AgeBand.minor : AgeBand.adult));
    });
  });

  test('a user born 13 years ago counts as 12', () {
    expect(ageBand(2013, 2026, _cfg), AgeBand.belowMinimum);
    expect(ageBand(2012, 2026, _cfg), AgeBand.minor);
    expect(ageBand(2009, 2026, _cfg), AgeBand.adult);
  });

  test('display names lose control characters only', () {
    expect(sanitizeDisplayName(' Ada\u0000 Love\nlace '), ' Ada Lovelace ');
    expect(isValidDisplayName('   '), isFalse);
    expect(isValidDisplayName('a' * 80), isTrue);
    expect(isValidDisplayName('a' * 81), isFalse);
  });

  test('consent state follows the newest record that is not withdrawn', () {
    final records = [
      _r(ConsentType.terms, '2025-06', at: 1),
      _r(ConsentType.terms, '2026-01', at: 2),
      _r(ConsentType.privacy, '2025-06'),
      _r(ConsentType.analytics, '2026-01', withdrawn: true),
    ];
    final s = ConsentState.from(records, _cfg);
    expect(s.termsCurrent, isTrue);
    expect(s.privacyCurrent, isFalse);
    expect(s.legalCurrent, isFalse);
    expect(s.analytics, isFalse);
    expect(s.crashReports, isNull); // a separate choice, not decided here
    expect(s.parentalConsent, isFalse);
    expect(minorBlocked(AgeBand.minor, s), isTrue);
    expect(minorBlocked(AgeBand.adult, s), isFalse);
  });

  test('draft resumes at the first incomplete step and survives malformed input', () {
    const empty = OnboardingDraft();
    expect(empty.firstIncomplete, OnboardingStep.profile);
    final named = empty.copyWith(displayName: 'Ada', birthYear: 2000);
    expect(named.firstIncomplete, OnboardingStep.preferences);
    final done = named.copyWith(
      preferencesDone: true,
      inferencePreference: InferencePreference.onDeviceWithCloudFallback,
    );
    expect(done.firstIncomplete, OnboardingStep.consent);
    final back = OnboardingDraft.fromJson(done.toJson());
    expect(back.firstIncomplete, OnboardingStep.consent);
    expect(back.inferencePreference, InferencePreference.onDeviceWithCloudFallback);
    expect(OnboardingDraft.fromJson({'birthYear': 'x', 'inferencePreference': 'zzz'}).birthYear, isNull);
  });
  test('usage statistics and crash reports are decided separately', () {
    final s = ConsentState.from([_r(ConsentType.crashReports, '2026-01')], _cfg);
    expect((s.analytics, s.crashReports), (null, true));
    const draft = OnboardingDraft(analytics: false);
    expect(draft.telemetryDecided, isFalse);
    final both = OnboardingDraft.fromJson({...draft.toJson(), 'crashReports': true});
    expect((both.analytics, both.crashReports, both.telemetryDecided), (false, true, true));
  });
}
