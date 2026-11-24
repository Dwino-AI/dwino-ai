import 'package:dwino_ai/core/age/age.dart';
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
    forAll(combine3(integer(min: 1900, max: 2026), integer(min: 1, max: 12), integer(min: 1, max: 12)), (v) {
      final (birth, birthMonth, nowMonth) = v;
      final now = DateTime.utc(2026, nowMonth, 15);
      final age = youngestAge(birthYear: birth, birthMonth: birthMonth, now: now);
      expect(age, 2026 - birth - (nowMonth > birthMonth ? 0 : 1));
      final band = ageBand(birthYear: birth, birthMonth: birthMonth, now: now, config: _cfg);
      expect(band, age < 13 ? AgeBand.belowMinimum : (age < 16 ? AgeBand.minor : AgeBand.adult));
    });
  });

  test('a user born in the current month is not yet 13', () {
    final now = DateTime.utc(2026, 11, 15);
    expect(ageBand(birthYear: 2013, birthMonth: 11, now: now, config: _cfg), AgeBand.belowMinimum);
    expect(ageBand(birthYear: 2013, birthMonth: 10, now: now, config: _cfg), AgeBand.minor);
    expect(ageBand(birthYear: 2010, birthMonth: 10, now: now, config: _cfg), AgeBand.adult);
  });

  test('the year picker starts at the first year that is always below the Minimum_Age', () {
    final years = selectableBirthYears(2026, _cfg);
    expect(years.first, 2014);
    expect(years.last, 1926);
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
    expect(named.firstIncomplete, OnboardingStep.profile); // the month is missing too
    final withMonth = named.copyWith(birthMonth: 5);
    expect(withMonth.firstIncomplete, OnboardingStep.preferences);
    final done = withMonth.copyWith(
      preferencesDone: true,
      inferencePreference: InferencePreference.onDeviceWithCloudFallback,
    );
    expect(done.firstIncomplete, OnboardingStep.consent);
    final back = OnboardingDraft.fromJson(done.toJson());
    expect(back.firstIncomplete, OnboardingStep.consent);
    expect(back.inferencePreference, InferencePreference.onDeviceWithCloudFallback);
    expect(OnboardingDraft.fromJson({'birthMonth': 'x'}).birthMonth, isNull);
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
