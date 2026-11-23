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
      expect(shouldShowRecommendedUpdate(installed: '1.10.0', recommended: '1.9.0', lastShown: null, now: now), isFalse);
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

  group('deployed web build', () {
    test('a different version.json means a newer build', () {
      expect(deployedBuildChanged('{"build_number":"1"}', '{"build_number":"2"}'), isTrue);
    });
    test('the same, or one that could not be read, never prompts', () {
      expect(deployedBuildChanged('{"build_number":"1"}', '{"build_number":"1"}'), isFalse);
      expect(deployedBuildChanged(null, '{"build_number":"2"}'), isFalse);
      expect(deployedBuildChanged('{"build_number":"1"}', null), isFalse);
    });
  });
}
