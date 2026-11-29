// Property tests for lazy probes and inconclusive results (spec: startup-loading-and-browser-capability-rework,
// task 3.16, design Property 3). The basic `ensure` and `retry` behaviour is in `capability_controller_test.dart`;
// this file adds the generated outcome timelines, the Self_Test counting and the shape of the `Probe` enum.
//
// **Validates: Requirements 2.11, 2.11b, 2.11c, 2.13, 2.14, 2.16**
import 'dart:io';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

enum _Outcome { available, unavailable, inconclusive }

/// Fake probe runner. Each call answers from the next entry of the timeline (the last entry repeats), so a test
/// controls what every probe reports on every run without any clock.
class _Runner {
  _Runner(this.timeline);
  final List<Map<Probe, _Outcome>> timeline;
  int calls = 0;

  Future<ProbeSnapshot> call() async {
    final step = timeline[calls < timeline.length ? calls : timeline.length - 1];
    calls++;
    await Future<void>.delayed(Duration.zero);
    return ProbeSnapshot(
      platform: _web,
      results: {
        for (final e in step.entries)
          if (e.value != _Outcome.inconclusive) e.key: e.value == _Outcome.available,
      },
      inconclusive: {
        for (final e in step.entries)
          if (e.value == _Outcome.inconclusive) e.key,
      },
    );
  }
}

class _CountingSelfTest extends SelfTestCase {
  _CountingSelfTest(this.feature);
  @override
  final Feature feature;
  int runs = 0;

  @override
  Future<Verdict> run() async {
    runs++;
    return const Verdict.pass();
  }
}

class _FailingSelfTest extends SelfTestCase {
  _FailingSelfTest(this.feature);
  @override
  final Feature feature;
  bool pass = false;

  @override
  Future<Verdict> run() async => pass ? const Verdict.pass() : const Verdict.fail('failed');
}

Future<ProviderContainer> _container(_Runner runner, {List<SelfTestCase> cases = const []}) async {
  SharedPreferences.setMockInitialValues({});
  PackageInfo.setMockInitialValues(
    appName: 'dwino',
    packageName: 'ai.dwino',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      probeRunnerProvider.overrideWithValue(runner.call),
      selfTestCasesProvider.overrideWithValue(cases),
      modelPackReadyProvider.overrideWithValue(false),
      flagEnabledProvider(Flag.selfTestRefresh).overrideWithValue(false),
    ],
  );
}

/// What the Support_Matrix must say for the probes of one feature: a missing probe wins, then an unfinished one.
FeatureState _expected(Iterable<_Outcome> outcomes) {
  if (outcomes.contains(_Outcome.unavailable)) return FeatureState.unavailable;
  if (outcomes.contains(_Outcome.inconclusive)) return FeatureState.inconclusive;
  return FeatureState.unverified;
}

void main() {
  final webProbes = {for (final f in Feature.values) f: f.probes(web: true)};
  final outcome = constantFrom(_Outcome.values);
  // The hybrid probe is answered by the Hybrid_Bridge, not by the probe runner, so it is not driven from here.
  final probedFeatures = Feature.values.where((f) => f != Feature.hybrid).toList();

  group('Probe enum', () {
    test('holds only the remaining probes', () {
      expect(Probe.values.map((p) => p.name).toSet(), {
        'webGpu',
        'webCodecsVideoH264',
        'webCodecsAudioOpus',
        'hybrid',
        'nativeVideoEncoder',
        'embedderSupported',
        'textToSpeechSupported',
        'audioClassifierSupported',
      });
    });

    test('every feature maps only to remaining probes, none for VAD and Turn_Detector', () {
      for (final web in [true, false]) {
        expect(Feature.vad.probes(web: web), isEmpty);
        expect(Feature.turnDetector.probes(web: web), isEmpty);
        for (final f in Feature.values) {
          expect(Probe.values.toSet().containsAll(f.probes(web: web)), isTrue);
        }
      }
    });
  });

  group('timeout is inconclusive, never missing', () {
    property('an unfinished probe is never reported as unavailable, whatever the other probes say', () {
      forAll(combine2(constantFrom(probedFeatures), list(outcome, minLength: 2, maxLength: 2)), (v) async {
        final (feature, outcomes) = v;
        final probes = webProbes[feature]!;
        final step = {for (var i = 0; i < probes.length; i++) probes[i]: outcomes[i % outcomes.length]};
        final c = await _container(_Runner([step]));
        try {
          await c.read(capabilityControllerProvider.notifier).ensure(feature);
          final state = c.read(capabilityControllerProvider);
          final expected = probes.isEmpty ? FeatureState.unverified : _expected(step.values);
          expect(state.resolution(feature).state, expected);
          // `unavailable` only comes from a probe that really reported missing.
          if (!step.values.contains(_Outcome.unavailable)) {
            expect(state.resolution(feature).state, isNot(FeatureState.unavailable));
          }
          expect(state.matrix!.states[feature], expected);
        } finally {
          c.dispose();
        }
      });
    });

    property('SupportMatrix agrees: an inconclusive snapshot is never unavailable for that probe alone', () {
      forAll(constantFrom(Probe.values.where((p) => p != Probe.hybrid).toList()), (probe) {
        final m = SupportMatrix.evaluate(
          ProbeSnapshot(platform: _web, results: {for (final p in Probe.values) p: true}, inconclusive: {probe}),
        );
        for (final f in Feature.values) {
          if (f.probes(web: true).contains(probe)) {
            expect(m.states[f], isNot(FeatureState.unavailable), reason: '${f.code} with $probe unfinished');
          }
        }
      });
    });
  });

  group('ensure and retry over generated timelines', () {
    property('nothing runs before ensure, a conclusive result is cached, an inconclusive one is not', () {
      forAll(
        combine2(
          constantFrom([Feature.videoEncoder, Feature.retrieval, Feature.localTts]),
          list(outcome, minLength: 1, maxLength: 4),
        ),
        (v) async {
          final (feature, outcomes) = v;
          final probes = webProbes[feature]!;
          final timeline = [
            for (final o in outcomes) {for (final p in probes) p: o},
          ];
          final runner = _Runner(timeline);
          final c = await _container(runner);
          try {
            final controller = c.read(capabilityControllerProvider.notifier);
            expect(runner.calls, 0);
            expect(c.read(capabilityControllerProvider).probed, isEmpty);

            // Concurrent calls share one run.
            await Future.wait([controller.ensure(feature), controller.ensure(feature)]);
            expect(runner.calls, 1);

            // Repeated calls: a conclusive first result is cached, an inconclusive one runs the probes again, and the
            // run moves to the next entry of the timeline.
            var expectedCalls = 1;
            var conclusive = outcomes.first != _Outcome.inconclusive;
            for (var i = 1; i < outcomes.length; i++) {
              await controller.ensure(feature);
              if (!conclusive) {
                expectedCalls++;
                conclusive = outcomes[i] != _Outcome.inconclusive;
              }
              expect(runner.calls, expectedCalls);
            }

            // `retry` always replaces the cached result with a fresh run.
            final before = runner.calls;
            await controller.retry(feature);
            expect(runner.calls, before + 1);
            final last = outcomes[(before).clamp(0, outcomes.length - 1)];
            expect(
              c.read(capabilityControllerProvider).resolution(feature).state,
              _expected([for (final _ in probes) last]),
            );
          } finally {
            c.dispose();
          }
        },
      );
    });

    test('after inconclusive only a real failure of the operation demotes the feature', () async {
      final runner = _Runner([
        {Probe.webCodecsVideoH264: _Outcome.available, Probe.webCodecsAudioOpus: _Outcome.inconclusive},
      ]);
      final c = await _container(runner);
      addTearDown(c.dispose);
      final controller = c.read(capabilityControllerProvider.notifier);
      await controller.ensure(Feature.videoEncoder);
      var resolution = c.read(capabilityControllerProvider).resolution(Feature.videoEncoder);
      expect(resolution.state, FeatureState.inconclusive);
      expect(c.read(capabilityControllerProvider).demoted, isEmpty);

      // The real operation succeeds: nothing is marked failed.
      controller.reportSuccess(Feature.videoEncoder);
      expect(c.read(capabilityControllerProvider).demoted, isEmpty);

      // Only repeated real failures demote it.
      await controller.reportFailure(Feature.videoEncoder);
      await controller.reportFailure(Feature.videoEncoder);
      expect(c.read(capabilityControllerProvider).demoted, isEmpty);
      await controller.reportFailure(Feature.videoEncoder);
      resolution = c.read(capabilityControllerProvider).resolution(Feature.videoEncoder);
      expect(resolution.state, FeatureState.demoted);
    });

    test('a Retry that passes ends a runtime demotion; one that does not pass keeps it', () async {
      final runner = _Runner([
        {Probe.webCodecsVideoH264: _Outcome.available, Probe.webCodecsAudioOpus: _Outcome.available},
      ]);
      final failing = _FailingSelfTest(Feature.videoEncoder);
      final c = await _container(runner, cases: [failing]);
      addTearDown(c.dispose);
      final controller = c.read(capabilityControllerProvider.notifier);
      FeatureState state() => c.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state;
      for (var i = 0; i < 3; i++) {
        await controller.reportFailure(Feature.videoEncoder);
      }
      expect(state(), FeatureState.demoted);

      await controller.retry(Feature.videoEncoder);
      expect(state(), FeatureState.demoted, reason: 'the check did not pass');

      failing.pass = true;
      await controller.retry(Feature.videoEncoder);
      expect(state(), FeatureState.available);
      expect(c.read(capabilityControllerProvider).demoted, isEmpty);
      expect(c.read(capabilityControllerProvider).reports[Feature.videoEncoder]?.reasonCode, '');
    });
  });

  group('Self_Tests run lazily', () {
    test('the video-encoder Self_Test runs once when the feature is ensured, and not before', () async {
      final test = _CountingSelfTest(Feature.videoEncoder);
      final other = _CountingSelfTest(Feature.localTts);
      final runner = _Runner([
        {Probe.webCodecsVideoH264: _Outcome.available, Probe.webCodecsAudioOpus: _Outcome.available},
      ]);
      final c = await _container(runner, cases: [test, other]);
      addTearDown(c.dispose);

      // Creating the controller and reading its state (the first frames) runs nothing.
      c.read(capabilityControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(runner.calls, 0);
      expect(test.runs, 0);

      final controller = c.read(capabilityControllerProvider.notifier);
      await Future.wait([controller.ensure(Feature.videoEncoder), controller.ensure(Feature.videoEncoder)]);
      expect(runner.calls, 1);
      expect(test.runs, 1);
      expect(other.runs, 0, reason: 'a feature that is not in use is not tested');

      await controller.ensure(Feature.videoEncoder);
      expect(test.runs, 1);
      expect(c.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state, FeatureState.available);
    });

    test('an unavailable probe skips the Self_Test', () async {
      final test = _CountingSelfTest(Feature.videoEncoder);
      final runner = _Runner([
        {Probe.webCodecsVideoH264: _Outcome.unavailable, Probe.webCodecsAudioOpus: _Outcome.available},
      ]);
      final c = await _container(runner, cases: [test]);
      addTearDown(c.dispose);
      await c.read(capabilityControllerProvider.notifier).ensure(Feature.videoEncoder);
      expect(test.runs, 0);
    });

    test('the app start-up code runs no probe itself; the setup flow does them before a session, the session open runs none', () {
      String read(String path) => File(path).readAsStringSync();
      for (final startup in ['lib/bootstrap/bootstrap.dart', 'lib/app.dart', 'lib/core/routing/app_router.dart']) {
        final source = read(startup);
        expect(source, isNot(contains('.ensure(')), reason: startup);
        expect(source, isNot(contains('runPlatformProbes()')), reason: startup);
      }
      expect(read('lib/core/capability/capability_providers.dart'), isNot(contains('Future<void> start(')));
      final session = read('lib/features/tutor/session/tutor_session_runtime.dart');
      // The checks run in the setup flow (start-up run and the home screen's sheet), never in the session itself.
      expect(session, isNot(contains('.ensure(')));
      expect(session, isNot(contains('.restore(')));
      expect(session, isNot(contains('.retry(')));
      expect(read('lib/features/models/model_setup_flow.dart'), contains('capability.ensure(Feature.videoEncoder)'));
    });
  });
}
