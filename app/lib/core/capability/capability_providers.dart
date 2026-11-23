import 'dart:async';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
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
import 'package:flutter/widgets.dart';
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

/// Capability probes, self-tests and runtime demotion (Requirement 32). Everything runs after the first frame and
/// never blocks a screen.
@Riverpod(keepAlive: true)
class CapabilityController extends _$CapabilityController {
  final RuntimeDemotion _demotion = RuntimeDemotion();
  SelfTestCache? _cache;
  bool _started = false;

  @override
  CapabilityState build() => const CapabilityState();

  /// Runs the probes, then the self-tests of the features that passed their probes. Safe to call more than once.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final snapshot = await ref.read(probeRunnerProvider)();
    final matrix = SupportMatrix.evaluate(snapshot);
    state = state.copyWith(probes: snapshot, matrix: matrix);
    for (final MapEntry(:key, :value) in matrix.states.entries) {
      _log(CapabilityProbe(feature: key.code, result: value == FeatureState.unavailable ? 'unavailable' : 'present'));
    }
    await _runSelfTests(matrix);
  }

  Future<void> _runSelfTests(MatrixResult matrix) async {
    final version = (await PackageInfo.fromPlatform()).version;
    final cache = _cache = SelfTestCache(
      _PrefsSelfTestStore(ref.read(sharedPreferencesProvider)),
      appVersion: version,
      platformToken: state.probes!.platform.cacheToken,
    );
    final force = ref.read(flagEnabledProvider(Flag.selfTestRefresh));
    if (force) await cache.clear();
    final cases = [
      for (final c in ref.read(selfTestCasesProvider))
        if (matrix.states[c.feature] != FeatureState.unavailable) c,
    ];
    await SelfTestRunner(cache: cache).run(
      cases,
      force: force,
      onOutcome: (feature, outcome) {
        state = state.copyWith(outcomes: {...state.outcomes, feature: outcome});
        _log(CapabilityProbe(feature: feature.code, result: outcome.result.name, selfTest: true));
      },
    );
  }

  /// Runs the Self_Tests that have no verdict yet. Called when the Model_Pack becomes ready, because the voice
  /// tests could not run before.
  Future<void> retestUnverified() async {
    final matrix = state.matrix;
    final cache = _cache;
    if (matrix == null || cache == null) return;
    final cases = [
      for (final c in ref.read(selfTestCasesProvider))
        if (matrix.states[c.feature] != FeatureState.unavailable &&
            !(state.outcomes[c.feature]?.result == SelfTestResult.passed ||
                state.outcomes[c.feature]?.result == SelfTestResult.failed))
          c,
    ];
    await SelfTestRunner(cache: cache).run(
      cases,
      onOutcome: (feature, outcome) {
        state = state.copyWith(outcomes: {...state.outcomes, feature: outcome});
        _log(CapabilityProbe(feature: feature.code, result: outcome.result.name, selfTest: true));
      },
    );
  }

  /// Updates one probe after the fact, for example the hybrid bridge reporting its status (task 23).
  void updateProbe(Probe probe, bool value) {
    final snapshot = state.probes;
    if (snapshot == null || snapshot.has(probe) == value) return;
    final next = ProbeSnapshot(platform: snapshot.platform, results: {...snapshot.results, probe: value});
    state = state.copyWith(probes: next, matrix: SupportMatrix.evaluate(next));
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

/// True when the browser lacks a required capability. Read by the Route_Guard.
@Riverpod(keepAlive: true)
bool unsupportedBrowser(Ref ref) => ref.watch(capabilityControllerProvider.select((s) => s.unsupportedBrowser));

/// Starts the probes after the first frame. Watched by the app root.
@Riverpod(keepAlive: true)
void capabilityStartup(Ref ref) {
  ref.listen(modelPackReadyProvider, (_, ready) {
    if (ready) unawaited(ref.read(capabilityControllerProvider.notifier).retestUnverified());
  });
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(ref.read(capabilityControllerProvider.notifier).start());
  });
}

/// Whether [feature] may be used itself (probe and Self_Test passed). Otherwise use its fallback.
@riverpod
bool featureUsable(Ref ref, Feature feature) =>
    ref.watch(capabilityControllerProvider.select((s) => s.resolution(feature).usable));
