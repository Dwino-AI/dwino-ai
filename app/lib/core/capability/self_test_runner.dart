// Runs the Self_Tests in the background (Requirement 32.8, 32.11, 32.12). Pure Dart.
import 'dart:async';
import 'dart:convert';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';

/// One feature's test on bundled fixed input. [run] returns a verdict, or throws when the feature cannot run.
abstract class SelfTestCase {
  const SelfTestCase();
  Feature get feature;
  Future<Verdict> run();

  /// Whether the test needs the feature's model on the device. Such a test is skipped (not run, not recorded) until
  /// the model is installed.
  bool get needsModel => false;

  /// Forgets cached open failures and handles, so the next [run] starts from scratch (the Retry action, a removed
  /// model).
  Future<void> reset() async {}
}

/// Thrown by a [SelfTestCase] when the feature cannot run; [code] is analytics-safe (never content).
class SelfTestFailure implements Exception {
  final String code;
  const SelfTestFailure(this.code);
  @override
  String toString() => 'SelfTestFailure($code)';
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

/// Results cached per feature, app version and platform for [ttl] (7 days). Only passes and failures are cached:
/// an error or a timeout says nothing about the feature, so it is tried again at the next start.
class SelfTestCache {
  static const Duration ttl = Duration(days: 7);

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

  SelfTestOutcome? read(Feature feature, DateTime now) {
    final entry = _load()[_key(feature)];
    if (entry is! Map) return null;
    final result = entry['r'];
    final atMs = entry['t'];
    if (atMs is! int || (result != 'passed' && result != 'failed')) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(atMs, isUtc: true);
    if (now.difference(at) >= ttl || at.isAfter(now.add(const Duration(minutes: 5)))) return null;
    return SelfTestOutcome(
      result == 'passed' ? SelfTestResult.passed : SelfTestResult.failed,
      at,
      code: (entry['c'] as String?) ?? '',
    );
  }

  Future<void> write(Feature feature, SelfTestOutcome outcome) async {
    if (outcome.result != SelfTestResult.passed && outcome.result != SelfTestResult.failed) return;
    final all = _load();
    all[_key(feature)] = {
      'r': outcome.result == SelfTestResult.passed ? 'passed' : 'failed',
      't': outcome.at.millisecondsSinceEpoch,
      'c': outcome.code,
    };
    await _store.write(jsonEncode(all));
  }

  /// Forgets a feature's result, for every version, so the next start tests it again (Requirement 32.11).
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

  /// Runs [cases] one after the other, so a heavy test never competes with another for the CPU. A cached result is
  /// reused unless [force]. [onOutcome] fires after each feature. A case that throws is `error`, one that exceeds
  /// [timeout] is `timedOut`; neither is cached.
  Future<Map<Feature, SelfTestOutcome>> run(
    Iterable<SelfTestCase> cases, {
    bool force = false,
    void Function(Feature feature, SelfTestOutcome outcome)? onOutcome,
  }) async {
    final results = <Feature, SelfTestOutcome>{};
    for (final testCase in cases) {
      final feature = testCase.feature;
      if (!force) {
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
    try {
      final verdict = await testCase.run().timeout(timeout);
      return SelfTestOutcome(verdict.passed ? SelfTestResult.passed : SelfTestResult.failed, now(), code: verdict.code);
    } on TimeoutException {
      return SelfTestOutcome(SelfTestResult.timedOut, now(), code: 'timeout');
    } on SelfTestFailure catch (e) {
      return SelfTestOutcome(SelfTestResult.error, now(), code: e.code);
    } catch (_) {
      return SelfTestOutcome(SelfTestResult.error, now(), code: 'error');
    }
  }
}
