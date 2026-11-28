// Runs the Self_Tests in the background (Requirement 32.8, 32.11, 32.12). Pure Dart.
import 'dart:async';
import 'dart:convert';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/utils/app_log.dart';

/// One feature's test on bundled fixed input. [run] returns a verdict, or throws when the feature cannot run.
abstract class SelfTestCase {
  const SelfTestCase();
  Feature get feature;
  Future<Verdict> run();

  /// Whether the test needs the feature's model on the device. Such a test is skipped (not run, not recorded) until
  /// the model is installed.
  bool get needsModel => false;

  /// How long the test may take, or null for the runner's default. A test that opens a downloaded model includes
  /// the model load, which on the web can take several seconds the first time.
  Duration? get timeout => null;

  /// Forgets cached open failures and handles, so the next [run] starts from scratch (the Retry action, a removed
  /// model).
  Future<void> reset() async {}
}

/// Thrown by a [SelfTestCase] when the feature cannot run; [code] is analytics-safe (never content).
class SelfTestFailure implements Exception {
  final String code;

  /// The original error behind the failure, for logs.
  final Object? cause;
  const SelfTestFailure(this.code, {this.cause});
  @override
  String toString() => 'SelfTestFailure($code${cause == null ? '' : ', cause: ${cause.runtimeType}: $cause'})';
}

/// Where cached results live (shared preferences in the app, a map in tests).
abstract interface class SelfTestStore {
  String? read();
  Future<void> write(String value);
}

class MemorySelfTestStore implements SelfTestStore {
  String? value;
  @override
  String? read() => value;
  @override
  Future<void> write(String v) async => value = v;
}

/// Passed results, kept per feature, app version and platform (OS or browser and version) with no expiry: a check that
/// passed is never repeated until the app or the platform changes, a model is downloaded again, or a Feature_Flag asks
/// for it. A failure, an error or a timeout is never stored, so every later use tries again.
class SelfTestCache {
  final SelfTestStore _store;
  final String appVersion;
  final String platformToken;
  SelfTestCache(this._store, {required this.appVersion, required this.platformToken});

  String _key(Feature f) => '${f.code}|$appVersion|$platformToken';

  Map<String, Object?> _load() {
    final raw = _store.read();
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, Object?> ? decoded : {};
    } on FormatException {
      return {};
    }
  }

  /// The stored pass of [feature], or null. Entries of other results (written by older builds) are ignored.
  SelfTestOutcome? read(Feature feature, DateTime now) {
    final entry = _load()[_key(feature)];
    if (entry is! Map || entry['r'] != 'passed') return null;
    final atMs = entry['t'];
    if (atMs is! int) return null;
    return SelfTestOutcome(
      SelfTestResult.passed,
      DateTime.fromMillisecondsSinceEpoch(atMs, isUtc: true),
      code: (entry['c'] as String?) ?? '',
    );
  }

  /// Stores a pass; anything else removes what was stored for [feature].
  Future<void> write(Feature feature, SelfTestOutcome outcome) async {
    // Entries of other app or platform versions of this feature are dropped, so the store does not grow.
    final all = _load()..removeWhere((k, _) => k.startsWith('${feature.code}|'));
    if (outcome.result == SelfTestResult.passed) {
      all[_key(feature)] = {'r': 'passed', 't': outcome.at.millisecondsSinceEpoch, 'c': outcome.code};
    }
    await _store.write(jsonEncode(all));
  }

  /// Forgets a feature's result, for every version, so the next use tests it again (Requirement 32.11).
  Future<void> invalidate(Feature feature) async {
    final all = _load()..removeWhere((k, _) => k.startsWith('${feature.code}|'));
    await _store.write(jsonEncode(all));
  }

  Future<void> clear() => _store.write('{}');
}

class SelfTestRunner {
  final SelfTestCache cache;
  final DateTime Function() now;
  final Duration timeout;
  SelfTestRunner({required this.cache, DateTime Function()? now, this.timeout = const Duration(seconds: 8)})
    : now = now ?? (() => DateTime.now().toUtc());

  /// Runs [cases] one after the other, so a heavy test never competes with another for the CPU. A stored pass is
  /// reused unless [force], or the feature is in [forceFor]. [onOutcome] fires after each feature. A case that throws
  /// is `error`, one that exceeds [timeout] is `timedOut`; only a pass is stored.
  Future<Map<Feature, SelfTestOutcome>> run(
    Iterable<SelfTestCase> cases, {
    bool force = false,
    Set<Feature> forceFor = const {},
    void Function(Feature feature, SelfTestOutcome outcome)? onOutcome,
  }) async {
    final results = <Feature, SelfTestOutcome>{};
    for (final testCase in cases) {
      final feature = testCase.feature;
      if (!force && !forceFor.contains(feature)) {
        final cached = cache.read(feature, now());
        if (cached != null) {
          results[feature] = cached;
          onOutcome?.call(feature, cached);
          continue;
        }
      }
      final outcome = await _runOne(testCase);
      await cache.write(feature, outcome);
      results[feature] = outcome;
      onOutcome?.call(feature, outcome);
      // Let the UI thread draw between tests.
      await Future<void>.delayed(Duration.zero);
    }
    return results;
  }

  Future<SelfTestOutcome> _runOne(SelfTestCase testCase) async {
    final watch = Stopwatch()..start();
    final feature = testCase.feature.code;
    final timeout = testCase.timeout ?? this.timeout;
    try {
      final verdict = await testCase.run().timeout(timeout);
      if (!verdict.passed) {
        AppLog.warning(
          LogCode.selfTestNotPassed,
          detail: 'Self_Test of $feature failed (code=${verdict.code}) after ${watch.elapsedMilliseconds} ms',
        );
      }
      return SelfTestOutcome(verdict.passed ? SelfTestResult.passed : SelfTestResult.failed, now(), code: verdict.code);
    } on TimeoutException {
      AppLog.warning(
        LogCode.selfTestNotPassed,
        detail: 'Self_Test of $feature timed out after ${timeout.inMilliseconds} ms',
      );
      return SelfTestOutcome(SelfTestResult.timedOut, now(), code: 'timeout');
    } on SelfTestFailure catch (e, s) {
      AppLog.warning(
        LogCode.selfTestNotPassed,
        error: e,
        stackTrace: s,
        detail: 'Self_Test of $feature could not run (code=${e.code}) after ${watch.elapsedMilliseconds} ms',
      );
      return SelfTestOutcome(SelfTestResult.error, now(), code: e.code);
    } catch (e, s) {
      AppLog.warning(
        LogCode.selfTestNotPassed,
        error: e,
        stackTrace: s,
        detail: 'Self_Test of $feature threw after ${watch.elapsedMilliseconds} ms',
      );
      return SelfTestOutcome(SelfTestResult.error, now(), code: 'error');
    }
  }
}
