// Preservation (spec: startup-loading-and-browser-capability-rework, task 2, Requirement 3.8a).
// Firestore on web keeps `persistenceEnabled: true` with `WebPersistentMultipleTabManager()`. `_configureFirestore`
// is private and needs Firebase, so this reads its source, as the other static checks do.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bootstrap configures the persistent multi-tab Firestore cache on web', () {
    final source = File('lib/bootstrap/bootstrap.dart').readAsStringSync();
    final start = source.indexOf('void _configureFirestore');
    expect(start, isNonNegative);
    final body = source.substring(start, source.indexOf('\n}\n', start));
    expect(body, contains('persistenceEnabled: true'));
    expect(body, contains('kIsWeb ? const WebPersistentMultipleTabManager() : null'));
    expect(body, contains('cacheSizeBytes: kFirestoreCacheBytes'));
  });

  // Task 3.24 (Requirements 2.11a, 3.8a): no memory cache, and no probe before the first Firestore operation.
  group('Firestore settings (task 3.24)', () {
    final source = File('lib/bootstrap/bootstrap.dart').readAsStringSync();
    final start = source.indexOf('void _configureFirestore');
    final body = source.substring(start, source.indexOf('\n}\n', start));

    test('the web settings use no memory cache and run no probe', () {
      expect(body, isNot(contains('MemoryCacheSettings')));
      expect(body, isNot(contains('memory')));
      expect(body, isNot(contains('persistenceEnabled: false')));
      expect(body, isNot(matches(RegExp(r'ensure\(|[pP]robe|capability'))));
    });

    test('no probe or capability check runs before the first Firestore operation', () {
      // Everything bootstrap executes up to and including the settings call.
      final bootstrapStart = source.indexOf('Future<void> bootstrap(');
      final beforeSettings = source.substring(bootstrapStart, source.indexOf('_configureFirestore(config);'));
      expect(
        beforeSettings,
        isNot(matches(RegExp(r'\.ensure\(|\.retry\(|runPlatformProbes\(|runSelfTest|capabilityController'))),
      );
      // Settings are applied before any Firestore use in bootstrap.
      final settingsAt = source.indexOf('_configureFirestore(config);');
      final firstUse = RegExp(r'FirebaseFirestore\.instance(For)?\(').allMatches(source).map((m) => m.start);
      expect(firstUse.where((i) => i < settingsAt && i > bootstrapStart), isEmpty);
    });

    test('the probe runner is only registered, not invoked, by bootstrap', () {
      expect(source, contains('probeRunnerProvider.overrideWithValue(runPlatformProbes)'));
      expect(source, isNot(contains('runPlatformProbes(')));
    });
  });
}
