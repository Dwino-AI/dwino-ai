import 'dart:math';

import 'package:dwino_ai/core/services/app_update/update_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 5, 10, 12);

  group('recommended version banner', () {
    test('shows when the installed version is below the recommended one and none was shown today', () {
      expect(shouldShowRecommendedUpdate(installed: '1.2.0', recommended: '1.3.0', lastShown: null, now: now), isTrue);
    });
    test('does not show at or above the recommended version, or when a version is unknown', () {
      expect(shouldShowRecommendedUpdate(installed: '1.3.0', recommended: '1.3.0', lastShown: null, now: now), isFalse);
      expect(
        shouldShowRecommendedUpdate(installed: '1.10.0', recommended: '1.9.0', lastShown: null, now: now),
        isFalse,
      );
      expect(shouldShowRecommendedUpdate(installed: null, recommended: '1.3.0', lastShown: null, now: now), isFalse);
      expect(shouldShowRecommendedUpdate(installed: '1.0.0', recommended: null, lastShown: null, now: now), isFalse);
    });
    test('shows at most once per day', () {
      expect(
        shouldShowRecommendedUpdate(
          installed: '1.0.0',
          recommended: '2.0.0',
          lastShown: now.subtract(const Duration(hours: 23)),
          now: now,
        ),
        isFalse,
      );
      expect(
        shouldShowRecommendedUpdate(
          installed: '1.0.0',
          recommended: '2.0.0',
          lastShown: now.subtract(const Duration(hours: 24)),
          now: now,
        ),
        isTrue,
      );
    });
  });

  group('parseBuildIdentity', () {
    test('reads a flutter version.json, with a string or an integer build number', () {
      const expected = BuildIdentity('1.2.0', '7');
      expect(parseBuildIdentity('{"app_name":"a","version":"1.2.0","build_number":"7","package_name":"a"}'), expected);
      expect(parseBuildIdentity('{"version":"1.2.0","build_number":7}'), expected);
    });
    test('ignores whitespace and key order', () {
      expect(
        parseBuildIdentity('  {\n "build_number": "7",\n "version": "1.2.0" }\n'),
        parseBuildIdentity('{"version":"1.2.0","build_number":"7"}'),
      );
    });
    test('returns null for HTML, empty, invalid JSON and missing or wrong fields', () {
      for (final body in [
        '<!DOCTYPE html><html></html>',
        '',
        '[1]',
        '{"version":"1.2.0"}',
        '{"build_number":"7"}',
        '{"version":"","build_number":"7"}',
        '{"version":"1.2.0","build_number":""}',
        '{"version":"1.2.0","build_number":7.5}',
        '{"version":1,"build_number":"7"}',
      ]) {
        expect(parseBuildIdentity(body), isNull, reason: body);
      }
    });
  });

  group('versionFileUrl', () {
    test('is the base-href root, whatever the route', () {
      expect(versionFileUrl('http://localhost:8080/', 5).toString(), 'http://localhost:8080/version.json?t=5');
      expect(versionFileUrl('https://x.app/app/', 5).toString(), 'https://x.app/app/version.json?t=5');
    });
  });

  group('deployed web build', () {
    const one = BuildIdentity('1.0.0', '1');
    const two = BuildIdentity('1.0.0', '2');
    test('a different identity means a newer build', () {
      expect(deployedBuildChanged(one, two), isTrue);
    });
    test('the same, or one that could not be read, never prompts', () {
      expect(deployedBuildChanged(one, const BuildIdentity('1.0.0', '1')), isFalse);
      expect(deployedBuildChanged(null, two), isFalse);
      expect(deployedBuildChanged(one, null), isFalse);
    });
    test('random read sequences prompt only between two valid, different reads', () {
      final random = Random(7);
      for (var run = 0; run < 200; run++) {
        BuildIdentity? baseline;
        for (var i = 0; i < 8; i++) {
          final read = switch (random.nextInt(4)) {
            0 => null,
            1 => parseBuildIdentity('<html>${random.nextInt(9)}</html>'),
            _ => BuildIdentity('1.0.0', '${random.nextInt(3)}'),
          };
          final prompts = deployedBuildChanged(baseline, read);
          expect(prompts, baseline != null && read != null && baseline.buildNumber != read.buildNumber);
          baseline ??= read;
        }
      }
    });
  });
}
