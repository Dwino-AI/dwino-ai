import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_state.dart';
import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/search/embedder_providers.dart';
import 'package:dwino_ai/features/tutor/capture/capture_providers.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart';
import 'package:dwino_ai/features/tutor/voice/voice_models.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part '../../generated/core/capability/capability_providers.g.dart';

/// Runs the probe stage. Overridden by `bootstrap()` with the platform implementation, so this file (and the unit
/// tests that import it) never pulls in the MediaPipe plugins.
@Riverpod(keepAlive: true)
Future<ProbeSnapshot> Function() probeRunner(Ref ref) =>
    throw StateError('probeRunnerProvider must be overridden by bootstrap()');

/// The Self_Tests of the features that exist. Each feature task adds its case here (VAD and Turn_Detector, the video
/// encoder, Local_TTS, the Retrieval_Index, hybrid inference).
@Riverpod(keepAlive: true)
List<SelfTestCase> selfTestCases(Ref ref) => [
  ...ref.watch(voiceSelfTestsProvider),
  ...ref.watch(captureSelfTestsProvider),
  ...ref.watch(speechSelfTestsProvider),
  ...ref.watch(hybridSelfTestsProvider),
  ...ref.watch(searchSelfTestsProvider),
];

class _PrefsSelfTestStore implements SelfTestStore {
  static const key = 'capability.self_tests.v1';
  final SharedPreferences _prefs;
  _PrefsSelfTestStore(this._prefs);
  @override
  String? read() => _prefs.getString(key);
  @override
  Future<void> write(String value) => _prefs.setString(key, value);
}

/// Capability probes, self-tests and runtime demotion (Requirement 32). Nothing runs at start-up: a feature's probes
/// and Self_Test run when it is about to be used (`ensure`), off the route-guard path.
@Riverpod(keepAlive: true)
class CapabilityController extends _$CapabilityController {
  final RuntimeDemotion _demotion = RuntimeDemotion();
  final Map<Feature, Future<void>> _inflight = {};

  /// Features with a conclusive probe verdict this run. An inconclusive verdict is never cached.
  final Set<Feature> _conclusive = {};
  Future<ProbeSnapshot>? _snapshotInflight;
  SelfTestCache? _cache;
  bool _listening = false;
  StreamSubscription<HybridStatus>? _hybridSub;

  @override
  CapabilityState build() {
    ref.onDispose(() => _hybridSub?.cancel());
    return const CapabilityState();
  }

  /// Runs the probes of [feature], then its Self_Test, once per run. Concurrent calls share one run. A conclusive
  /// result is cached for the run; an `inconclusive` one is not, so the next call tries again. Never throws.
  Future<void> ensure(Feature feature) {
    if (_conclusive.contains(feature)) return Future.value();
    return _inflight[feature] ??= _ensure(feature).whenComplete(() {
      _inflight.remove(feature);
    });
  }

  /// Drops the cached result of [feature] and runs its probes and Self_Test again (the Retry action).
  Future<void> retry(Feature feature) async {
    await _inflight[feature];
    _conclusive.remove(feature);
    await _cache?.invalidate(feature);
    state = state.copyWith(outcomes: {...state.outcomes}..remove(feature));
    await ensure(feature);
  }

  Future<void> _ensure(Feature feature) async {
    _listenForModelPack();
    var fresh = await _run(feature);
    if (feature == Feature.hybrid) fresh = await _withHybrid(fresh);
    final merged = _merge(state.probes, fresh, feature.probes(web: fresh.platform.isWeb));
    final matrix = SupportMatrix.evaluate(merged);
    state = state.copyWith(probes: merged, matrix: matrix, probed: {...state.probed, feature});
    final verdict = matrix.states[feature]!;
    if (verdict != FeatureState.inconclusive) _conclusive.add(feature);
    _log(
      CapabilityProbe(
        feature: feature.code,
        result: switch (verdict) {
          FeatureState.unavailable => 'unavailable',
          FeatureState.inconclusive => 'inconclusive',
          _ => 'present',
        },
      ),
    );
    if (verdict == FeatureState.unavailable) return;
    await _runSelfTests([feature]);
  }

  /// One probe run, shared by features that ask at the same time. A runner that fails leaves the probes of the
  /// feature `inconclusive`: a failure to probe is not proof of absence.
  Future<ProbeSnapshot> _run(Feature feature) async {
    try {
      return await (_snapshotInflight ??= ref.read(probeRunnerProvider)().whenComplete(() => _snapshotInflight = null));
    } catch (_) {
      final platform = state.probes?.platform ?? const PlatformFacts(isWeb: kIsWeb, os: 'unknown', arch: 'unknown');
      return ProbeSnapshot(
        platform: platform,
        results: const {},
        inconclusive: feature.probes(web: platform.isWeb).toSet(),
      );
    }
  }

  ProbeSnapshot _merge(ProbeSnapshot? current, ProbeSnapshot fresh, List<Probe> probes) {
    final results = {...?current?.results};
    final inconclusive = {...?current?.inconclusive};
    for (final probe in probes) {
      inconclusive.remove(probe);
      if (fresh.inconclusive.contains(probe)) {
        inconclusive.add(probe);
      } else {
        results[probe] = fresh.results[probe] ?? false;
      }
    }
    return ProbeSnapshot(platform: fresh.platform, results: results, inconclusive: inconclusive);
  }

  /// The hybrid probe is the status of the Hybrid_Bridge, not a platform query. The bridge is also watched, so the
  /// Self_Test runs when the on-device model becomes ready.
  Future<ProbeSnapshot> _withHybrid(ProbeSnapshot snapshot) async {
    final bridge = ref.read(hybridBridgeProvider);
    var wasReady = false;
    _hybridSub ??= bridge.statuses.listen((status) {
      if (status is HybridReady && !wasReady) unawaited(retestUnverified());
      wasReady = status is HybridReady;
    });
    try {
      final status = await bridge.refresh();
      return ProbeSnapshot(
        platform: snapshot.platform,
        results: {...snapshot.results, Probe.hybrid: status is! HybridUnsupported},
        inconclusive: {...snapshot.inconclusive}..remove(Probe.hybrid),
      );
    } catch (_) {
      return ProbeSnapshot(
        platform: snapshot.platform,
        results: snapshot.results,
        inconclusive: {...snapshot.inconclusive, Probe.hybrid},
      );
    }
  }

  Future<SelfTestCache> _selfTestCache() async {
    final existing = _cache;
    if (existing != null) return existing;
    final version = (await PackageInfo.fromPlatform()).version;
    final cache = SelfTestCache(
      _PrefsSelfTestStore(ref.read(sharedPreferencesProvider)),
      appVersion: version,
      platformToken: state.probes!.platform.cacheToken,
    );
    if (ref.read(flagEnabledProvider(Flag.selfTestRefresh))) await cache.clear();
    return _cache = cache;
  }

  Future<void> _runSelfTests(Iterable<Feature> features) async {
    final wanted = features.toSet();
    final cases = [
      for (final c in ref.read(selfTestCasesProvider))
        if (wanted.contains(c.feature) && state.matrix?.states[c.feature] != FeatureState.unavailable) c,
    ];
    if (cases.isEmpty) return;
    final cache = await _selfTestCache();
    await SelfTestRunner(cache: cache).run(cases, onOutcome: _onOutcome);
  }

  void _onOutcome(Feature feature, SelfTestOutcome outcome) {
    state = state.copyWith(outcomes: {...state.outcomes, feature: outcome});
    _log(CapabilityProbe(feature: feature.code, result: outcome.result.name, selfTest: true));
  }

  /// Registered by the first `ensure`, so nothing is read before a feature is used.
  void _listenForModelPack() {
    if (_listening) return;
    _listening = true;
    ref.listen(modelPackReadyProvider, (_, ready) {
      if (ready) unawaited(retestUnverified());
    });
  }

  /// Runs the Self_Tests that have no verdict yet, for features already probed. Called when a model becomes ready,
  /// because the tests that need it could not run before.
  Future<void> retestUnverified() async {
    final matrix = state.matrix;
    if (matrix == null) return;
    final cases = [
      for (final c in ref.read(selfTestCasesProvider))
        if (state.probed.contains(c.feature) &&
            matrix.states[c.feature] != FeatureState.unavailable &&
            !(state.outcomes[c.feature]?.result == SelfTestResult.passed ||
                state.outcomes[c.feature]?.result == SelfTestResult.failed))
          c,
    ];
    if (cases.isEmpty) return;
    await SelfTestRunner(cache: await _selfTestCache()).run(cases, onOutcome: _onOutcome);
  }

  /// A feature failed at runtime. After 3 in a row it is demoted for the run and tested again at the next start.
  Future<void> reportFailure(Feature feature) async {
    if (!_demotion.reportFailure(feature)) return;
    state = state.copyWith(demoted: _demotion.demoted);
    await _cache?.invalidate(feature);
    _log(CapabilityProbe(feature: feature.code, result: 'demoted', selfTest: true));
  }

  void reportSuccess(Feature feature) => _demotion.reportSuccess(feature);

  /// The user has seen the fallback message for these features (once per run).
  void markAnnounced(Iterable<Feature> features) =>
      state = state.copyWith(announced: {...state.announced, ...features});

  void _log(AnalyticsEvent event) => ref.read(analyticsServiceProvider).log(event);
}

/// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.
@riverpod
bool featureUsable(Ref ref, Feature feature) =>
    ref.watch(capabilityControllerProvider.select((s) => s.resolution(feature).usable));
