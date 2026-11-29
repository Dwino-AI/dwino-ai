import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/capability/capability_state.dart';
import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart' show FileStatus;
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/search/embedder_providers.dart';
import 'package:dwino_ai/core/search/text_embedder.dart' show kEmbeddingModelFileId;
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

/// The model file of each feature that needs one and has a file in the Model_Pack. The hybrid model lives in the
/// browser or the OS, so its status comes from the bridge.
const Map<Feature, String> kFeatureModelFiles = {
  Feature.retrieval: kEmbeddingModelFileId,
  Feature.localTts: kPhononFileId,
  Feature.vad: kVadFileId,
  Feature.turnDetector: kTurnDetectorFileId,
};

/// Whether the model of [feature] is on the device and verified: the file is `ready` in the Model_Pack, or the hybrid
/// bridge is ready. A feature without a model is always installed.
@riverpod
bool modelInstalled(Ref ref, Feature feature) {
  if (feature == Feature.hybrid) return ref.read(hybridBridgeProvider).status is HybridReady;
  final id = kFeatureModelFiles[feature];
  if (id == null) return true;
  return ref.watch(modelPackStateProvider.select((s) => s[id]?.status)) == FileStatus.ready;
}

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
  final Set<Feature> _retrying = {};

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

  /// Runs the probes of [feature], then its Self_Test. Concurrent calls share one run. A feature whose check passed is
  /// not checked again; a Self_Test that failed, errored or timed out runs again at the next call, and an
  /// `inconclusive` probe too. Never throws.
  Future<void> ensure(Feature feature) {
    final running = _inflight[feature];
    if (running != null) return running;
    if (_conclusive.contains(feature) && !_selfTestUnsettled(feature)) return Future.value();
    // A block body: returning the removed entry (this very future) from whenComplete would make it wait for itself.
    return _inflight[feature] = _ensureAgain(feature).whenComplete(() {
      _inflight.remove(feature);
    });
  }

  /// The feature has a Self_Test result that is not a pass.
  bool _selfTestUnsettled(Feature feature) {
    final outcome = state.outcomes[feature];
    return outcome != null && outcome.result != SelfTestResult.passed;
  }

  Future<void> _ensureAgain(Feature feature) async {
    if (_selfTestUnsettled(feature)) {
      // A failed test runs again from scratch: drop the cached open failure or handle of its case.
      _conclusive.remove(feature);
      await _resetCases(feature);
    }
    await _ensure(feature);
  }

  Future<void> _resetCases(Feature feature) => _exclusive(() async {
    for (final c in ref.read(selfTestCasesProvider)) {
      if (c.feature != feature) continue;
      try {
        await c.reset();
      } catch (_) {}
    }
  });

  Future<void> _selfTestLock = Future.value();

  /// Runs [body] after every earlier self-test work ended. The tests of a feature share one model handle that each
  /// test opens and closes, so a download check, a session start and a Retry running at once would close the model
  /// under one another and end as "could not verify".
  Future<T> _exclusive<T>(Future<T> Function() body) {
    final result = _selfTestLock.then((_) => body());
    _selfTestLock = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Drops the cached result of [feature] and runs its probes and Self_Test again (the Retry action).
  /// The feature shows as `checking` until the run ends, and a [CheckReport] is published afterwards.
  Future<void> retry(Feature feature) async {
    // Busy at once: a run already in flight (for example the check after a download) can take seconds, and the
    // button must answer the tap meanwhile.
    _retrying.add(feature);
    _setChecking(feature, true);
    try {
      await _inflight[feature];
      _conclusive.remove(feature);
      await _forget(feature);
      await ensure(feature);
      // A Retry that passes ends a runtime demotion: the feature works again.
      if (state.outcomes[feature]?.result == SelfTestResult.passed && _demotion.demoted.contains(feature)) {
        _demotion.clear(feature);
        state = state.copyWith(demoted: _demotion.demoted);
      }
    } finally {
      _retrying.remove(feature);
      state = state.copyWith(
        checking: {...state.checking}..remove(feature),
        reports: {...state.reports, feature: CheckReport(DateTime.now().toUtc(), _reasonOf(feature))},
      );
    }
  }

  /// Drops the cached verdict, the outcome and every open failure or handle of [feature].
  Future<void> _forget(Feature feature) async {
    _conclusive.remove(feature);
    await _cache?.invalidate(feature);
    state = state.copyWith(outcomes: {...state.outcomes}..remove(feature));
    await _resetCases(feature);
  }

  /// The reason code the user sees after a Retry, empty when the feature is fine.
  String _reasonOf(Feature feature) {
    final outcome = state.outcomes[feature];
    if (outcome != null && outcome.result != SelfTestResult.passed) {
      return outcome.code.isEmpty ? outcome.result.name : outcome.code;
    }
    return state.resolution(feature).state == FeatureState.unavailable ? 'unavailable' : '';
  }

  void _setChecking(Feature feature, bool on) {
    final next = {...state.checking};
    on ? next.add(feature) : next.remove(feature);
    state = state.copyWith(checking: next);
  }

  Future<void> _ensure(Feature feature) async {
    _setChecking(feature, true);
    try {
      await _ensureInner(feature);
    } finally {
      // A Retry keeps the feature busy until its own run ends.
      if (!_retrying.contains(feature)) _setChecking(feature, false);
    }
  }

  Future<void> _ensureInner(Feature feature) async {
    final verdict = await _probe(feature);
    // A feature whose Self_Test waits for its model is not concluded: the next `ensure` runs again.
    final waitingForModel = _casesOf([feature]).any((c) => c.needsModel && !_installed(c.feature));
    if (verdict != FeatureState.inconclusive && !waitingForModel) _conclusive.add(feature);
    if (verdict == FeatureState.unavailable) return;
    await _runSelfTests([feature]);
  }

  /// Loads what is known about [feature] without running its Self_Test: its probes and a stored pass. For places
  /// where a test must not run, such as a Tutor session opening. The test itself runs after the model download
  /// (the setup sheet) or from a Retry. A check already running is waited for. Never throws.
  Future<void> restore(Feature feature) async {
    final running = _inflight[feature];
    if (running != null) return running;
    if (_conclusive.contains(feature) || state.outcomes[feature] != null) return;
    // Busy while the stored result is read, so the screen does not offer a check it is about to find.
    _setChecking(feature, true);
    try {
      final verdict = await _probe(feature);
      if (verdict == FeatureState.unavailable) {
        _conclusive.add(feature);
        return;
      }
      final cases = [
        for (final c in _casesOf([feature]))
          if (_runnable(c) && !_fresh.contains(c.feature)) c,
      ];
      if (cases.isEmpty) return;
      final cache = await _selfTestCache();
      final now = DateTime.now().toUtc();
      for (final c in cases) {
        // A check that ran meanwhile wins over the stored result.
        if (state.outcomes[c.feature] != null) continue;
        final stored = cache.read(c.feature, now);
        if (stored != null) _onOutcome(c.feature, stored);
      }
      if (state.outcomes[feature]?.result == SelfTestResult.passed) _conclusive.add(feature);
    } catch (_) {
      // Without a stored pass the feature stays unverified and the screen offers the check.
    } finally {
      if (!_retrying.contains(feature) && !_inflight.containsKey(feature)) _setChecking(feature, false);
    }
  }

  /// Runs the probes of [feature] and records them. Returns the verdict of the probes alone.
  Future<FeatureState> _probe(Feature feature) async {
    _listenForModelPack();
    var fresh = await _run(feature);
    if (feature == Feature.hybrid) fresh = await _withHybrid(fresh);
    final merged = _merge(state.probes, fresh, feature.probes(web: fresh.platform.isWeb));
    final matrix = SupportMatrix.evaluate(merged);
    state = state.copyWith(probes: merged, matrix: matrix, probed: {...state.probed, feature});
    final verdict = matrix.states[feature]!;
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
    return verdict;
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
    final cases = [
      for (final c in _casesOf(features))
        if (state.matrix?.states[c.feature] != FeatureState.unavailable && _runnable(c)) c,
    ];
    if (cases.isEmpty) return;
    final cache = await _selfTestCache();
    await _exclusive(() => SelfTestRunner(cache: cache).run(cases, forceFor: _takeFresh(cases), onOutcome: _onOutcome));
  }

  Iterable<SelfTestCase> _casesOf(Iterable<Feature> features) {
    final wanted = features.toSet();
    return ref.read(selfTestCasesProvider).where((c) => wanted.contains(c.feature));
  }

  bool _installed(Feature feature) => ref.read(modelInstalledProvider(feature));

  /// A test that needs its model runs only with the model installed.
  bool _runnable(SelfTestCase c) => !c.needsModel || _installed(c.feature);

  void _onOutcome(Feature feature, SelfTestOutcome outcome) {
    state = state.copyWith(outcomes: {...state.outcomes, feature: outcome});
    _log(CapabilityProbe(feature: feature.code, result: outcome.result.name, selfTest: true));
  }

  /// Watches the Model_Pack from now on, so a new or removed model file drops the verdict of its feature. Called when
  /// a download starts and by the first `ensure`; idempotent.
  void watchModelDownloads() => _listenForModelPack();

  Set<Feature> _modelFeatures() {
    try {
      return {
        for (final c in ref.read(selfTestCasesProvider))
          if (c.needsModel) c.feature,
      };
    } on Object {
      // The cases need Remote_Config; without it every feature with a model file is watched.
      return kFeatureModelFiles.keys.toSet();
    }
  }

  void _listenForModelPack() {
    if (_listening) return;
    _listening = true;
    // Only features whose Self_Test needs a model file, so the store is not opened for anything else.
    final needing = _modelFeatures();
    kFeatureModelFiles.forEach((feature, id) {
      if (!needing.contains(feature)) return;
      ref.listen(modelPackStateProvider.select((s) => s[id]?.status), (previous, status) {
        if (status == FileStatus.ready && previous == FileStatus.verifying) {
          // Just downloaded and its SHA-256 verified: a new file, so an earlier pass no longer counts. The test is
          // not run here, while other files may still download and verify: whoever started the download runs it
          // when the download ends (the setup sheet, the settings cards).
          _dropStale(feature, DateTime.now().toUtc());
        } else if (status == FileStatus.ready && previous != FileStatus.ready) {
          // Found on the device at start-up: only features already in use need a new look.
          if (!state.probed.contains(feature)) return;
          unawaited(setupChecked.contains(feature) ? restore(feature) : ensure(feature));
        } else if (status == FileStatus.missing && previous == FileStatus.ready) {
          unawaited(_forget(feature));
        }
      });
    });
  }

  /// Features whose Self_Test runs only from the model setup (after the download, or its Check action) or a Retry,
  /// never in the background: their test is heavy on the web and must not run next to a live voice session.
  static const Set<Feature> setupChecked = {Feature.vad, Feature.turnDetector};

  /// Features whose stored pass belongs to an older file: their next Self_Test runs without reading the cache.
  final Set<Feature> _fresh = {};

  void _dropStale(Feature feature, DateTime readyAt) {
    final outcome = state.outcomes[feature];
    if (outcome != null && !outcome.at.isBefore(readyAt)) return;
    _conclusive.remove(feature);
    _fresh.add(feature);
    if (outcome != null) state = state.copyWith(outcomes: {...state.outcomes}..remove(feature));
  }

  /// Takes the features of [cases] whose next run must skip the cache.
  Set<Feature> _takeFresh(Iterable<SelfTestCase> cases) {
    final taken = {
      for (final c in cases)
        if (_fresh.contains(c.feature)) c.feature,
    };
    _fresh.removeAll(taken);
    return taken;
  }

  /// Runs the Self_Tests that have no verdict yet, for features already probed. Called when a model becomes ready,
  /// because the tests that need it could not run before.
  Future<void> retestUnverified() async {
    final matrix = state.matrix;
    if (matrix == null) return;
    final cases = [
      for (final c in ref.read(selfTestCasesProvider))
        // A feature being checked right now runs its own test; a second one would share its model handle.
        if (state.probed.contains(c.feature) &&
            !setupChecked.contains(c.feature) &&
            !_inflight.containsKey(c.feature) &&
            matrix.states[c.feature] != FeatureState.unavailable &&
            _runnable(c) &&
            !(state.outcomes[c.feature]?.result == SelfTestResult.passed ||
                state.outcomes[c.feature]?.result == SelfTestResult.failed))
          c,
    ];
    if (cases.isEmpty) return;
    final cache = await _selfTestCache();
    await _exclusive(() => SelfTestRunner(cache: cache).run(cases, forceFor: _takeFresh(cases), onOutcome: _onOutcome));
  }

  /// A feature failed at runtime. After 3 in a row it is demoted for the run (until a Retry passes) and tested again at
  /// the next start.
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
