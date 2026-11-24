import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _cfg = ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: 't', privacyVersion: 'p');

void main() {
  test('born October 2013 is 13 in November 2026, born November 2013 is 12 until December', () {
    final nov = DateTime.utc(2026, 11, 15);
    expect(youngestAge(birthYear: 2013, birthMonth: 10, now: nov), 13);
    expect(youngestAge(birthYear: 2013, birthMonth: 11, now: nov), 12);
    expect(youngestAge(birthYear: 2013, birthMonth: 11, now: DateTime.utc(2026, 12, 1)), 13);
  });

  test('December birth month rolls over in January', () {
    expect(youngestAge(birthYear: 2013, birthMonth: 12, now: DateTime.utc(2026, 12, 31)), 12);
    expect(youngestAge(birthYear: 2013, birthMonth: 12, now: DateTime.utc(2027, 1, 1)), 13);
  });

  test('the date is read in UTC', () {
    // 23:30 on 30 Nov in UTC-5 is already 1 Dec in UTC.
    final local = DateTime.parse('2026-11-30T23:30:00-05:00');
    expect(youngestAge(birthYear: 2013, birthMonth: 11, now: local), 13);
  });

  test('isValidBirth rejects bad months, future births and impossible ages', () {
    final now = DateTime.utc(2026, 6, 10);
    expect(isValidBirth(birthYear: 2000, birthMonth: 6, now: now), isTrue);
    expect(isValidBirth(birthYear: 2000, birthMonth: 0, now: now), isFalse);
    expect(isValidBirth(birthYear: 2000, birthMonth: 13, now: now), isFalse);
    expect(isValidBirth(birthYear: 2026, birthMonth: 7, now: now), isFalse);
    expect(isValidBirth(birthYear: 2027, birthMonth: 1, now: now), isFalse);
    expect(isValidBirth(birthYear: 1900, birthMonth: 1, now: now), isFalse);
  });

  // Feature: onboarding-age-and-on-device-model-fixes, Property 3: Youngest age from birth month and year
  // **Validates: Requirements 2.1, 2.2**
  property('age follows the formula, never decreases and grows by 1 on the first day of month M+1', () {
    forAll(combine3(integer(min: 1900, max: 2026), integer(min: 1, max: 12), integer(min: 1900, max: 2100)), (v) {
      final (year, month, nowYear) = v;
      for (var nm = 1; nm <= 12; nm++) {
        final now = DateTime.utc(nowYear, nm, 1);
        expect(youngestAge(birthYear: year, birthMonth: month, now: now), nowYear - year - (nm > month ? 0 : 1));
      }
      final lastOfMonth = DateTime.utc(nowYear, month + 1, 0);
      final firstOfNext = DateTime.utc(nowYear, month + 1, 1); // month 12 rolls to January of the next year
      final before = youngestAge(birthYear: year, birthMonth: month, now: lastOfMonth);
      final after = youngestAge(birthYear: year, birthMonth: month, now: firstOfNext);
      expect(after, before + 1);
      final band = ageBand(birthYear: year, birthMonth: month, now: lastOfMonth, config: _cfg);
      expect(band, before < 13 ? AgeBand.belowMinimum : (before < 16 ? AgeBand.minor : AgeBand.adult));
    });
  });
}
