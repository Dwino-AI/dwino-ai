// Bug condition exploration (spec: onboarding-age-and-on-device-model-fixes, task 1, issues A and B).
// These tests encode the EXPECTED behavior and are meant to FAIL on the unfixed code.
import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/services/app_update/update_logic.dart';
import 'package:flutter_test/flutter_test.dart';

const _cfg = ConsentConfig(minimumAge: 13, consentAge: 16, termsVersion: 't', privacyVersion: 'p');

int _ageOf(int birthYear, int birthMonth, DateTime now) =>
    youngestAge(birthYear: birthYear, birthMonth: birthMonth, now: now);

AgeBand _bandOf(int birthYear, int birthMonth, DateTime now) =>
    ageBand(birthYear: birthYear, birthMonth: birthMonth, now: now, config: _cfg);

void main() {
  final nov2026 = DateTime.utc(2026, 11, 15);

  group('A: age from birth year only', () {
    test('born October 2013 in November 2026 is 13 and not below the minimum age', () {
      expect(_bandOf(2013, 10, nov2026), isNot(AgeBand.belowMinimum), reason: 'age 13 since 1 November 2026');
    });

    test('born November 2013 in November 2026 is 12', () {
      expect(_ageOf(2013, 11, nov2026), 12);
    });

    test('born October 2013 in November 2026 has the youngest age 13', () {
      expect(_ageOf(2013, 10, nov2026), 13);
    });
  });

  group('B: false reload banner', () {
    test('two different HTML fallback bodies are not a newer build', () {
      const page1 = '<!DOCTYPE html><html><body>start page t=1</body></html>';
      const page2 = '<!DOCTYPE html><html><body>start page t=2</body></html>';
      expect(deployedBuildChanged(parseBuildIdentity(page1), parseBuildIdentity(page2)), isFalse);
    });
  });
}
