// Preservation tests (spec onboarding-age-and-on-device-model-fixes, task 2, design Properties 2 and 4).
// They pass on the unfixed code and must pass after the fix.
// After the fix only the adapter below changes: it calls the month-aware function.
import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _cfg = ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: 't', privacyVersion: 'p');

/// The age band the app decides for a user.
AgeBand _bandOf(int birthYear, int birthMonth, DateTime now) =>
    ageBand(birthYear: birthYear, birthMonth: birthMonth, now: now, config: _cfg);

/// The year-only age that the unfixed code used. Independent of the code under test.
int _yearOnlyAge(int birthYear, DateTime now) => now.year - birthYear - 1;

int _rank(AgeBand b) => AgeBand.values.indexOf(b);

void main() {
  // Feature: onboarding-age-and-on-device-model-fixes, Property 4: Year-only decisions only move by the month
  // **Validates: Requirements 3.1, 3.2**
  property('a user clearly on one side of a threshold keeps the band whatever the month', () {
    forAll(combine3(integer(min: 1920, max: 2026), integer(min: 1, max: 12), integer(min: 1, max: 12)), (v) {
      final (birthYear, birthMonth, nowMonth) = v;
      final now = DateTime.utc(2026, nowMonth, 15);
      final old = _yearOnlyAge(birthYear, now);
      final band = _bandOf(birthYear, birthMonth, now);
      if (old >= _cfg.consentAge) expect(band, AgeBand.adult);
      if (old >= _cfg.minimumAge) expect(band, isNot(AgeBand.belowMinimum));
      if (old <= _cfg.minimumAge - 2) expect(band, AgeBand.belowMinimum);
      if (old <= _cfg.consentAge - 2) expect(band, isNot(AgeBand.adult));
      // The band never moves down against the old decision.
      expect(_rank(band), greaterThanOrEqualTo(_rank(_bandOf(birthYear, birthMonth, DateTime.utc(2026, 1, 1)))));
    });
  });

  test('below the Minimum_Age the account is refused, a minor without parental consent is blocked', () {
    const none = ConsentState(termsCurrent: true, privacyCurrent: true, parentalConsent: false, analytics: null);
    const given = ConsentState(termsCurrent: true, privacyCurrent: true, parentalConsent: true, analytics: null);
    final now = DateTime.utc(2026, 6, 1);
    expect(_bandOf(2020, 6, now), AgeBand.belowMinimum);
    expect(_bandOf(2012, 6, now), AgeBand.minor);
    expect(minorBlocked(AgeBand.minor, none), isTrue);
    expect(minorBlocked(AgeBand.minor, given), isFalse);
    expect(minorBlocked(AgeBand.adult, none), isFalse);
    expect(minorBlocked(AgeBand.belowMinimum, none), isFalse);
  });

  // **Validates: Requirements 3.13**
  property('display name: 1 to 80 characters, control characters removed, empty rejected', () {
    forAll(integer(min: 0, max: 100), (len) {
      final name = 'a' * len;
      expect(isValidDisplayName(sanitizeDisplayName(name)), len >= 1 && len <= 80);
    });
    expect(kDisplayNameMaxLength, 80);
    expect(sanitizeDisplayName('A\u0000d\u0007a'), 'Ada');
    expect(isValidDisplayName(sanitizeDisplayName('\u0000\u0001')), isFalse);
  });

  // **Validates: Requirements 3.3**
  test('the draft keeps birthYear by name and meaning', () {
    final draft = const OnboardingDraft().copyWith(displayName: 'Ada', birthYear: 2000);
    expect(draft.toJson()['birthYear'], 2000);
    expect(OnboardingDraft.fromJson(draft.toJson()).birthYear, 2000);
  });
}
