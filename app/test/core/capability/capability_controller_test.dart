// Lazy probes (spec: startup-loading-and-browser-capability-rework, task 3.6, design Property 3).
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

class _Runner {
  int calls = 0;
  Set<Probe> unfinished = {};
  Map<Probe, bool> results = {Probe.webCodecsVideoH264: true, Probe.webCodecsAudioOpus: true};

  Future<ProbeSnapshot> call() async {
    calls++;
    await Future<void>.delayed(Duration.zero);
    return ProbeSnapshot(platform: _web, results: results, inconclusive: unfinished);
  }
}

Future<(ProviderContainer, _Runner)> _setup() async {
  SharedPreferences.setMockInitialValues({});
  final runner = _Runner();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      probeRunnerProvider.overrideWithValue(runner.call),
      selfTestCasesProvider.overrideWithValue(const []),
      modelPackReadyProvider.overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  return (container, runner);
}

void main() {
  test('nothing is probed until a feature is ensured', () async {
    final (container, runner) = await _setup();
    final state = container.read(capabilityControllerProvider);
    expect(runner.calls, 0);
    expect(state.probed, isEmpty);
    expect(state.resolution(Feature.videoEncoder).state, FeatureState.unverified);
  });

  test('concurrent ensure calls share one probe run and a conclusive result is cached', () async {
    final (container, runner) = await _setup();
    final c = container.read(capabilityControllerProvider.notifier);
    await Future.wait([c.ensure(Feature.videoEncoder), c.ensure(Feature.videoEncoder)]);
    expect(runner.calls, 1);
    await c.ensure(Feature.videoEncoder);
    expect(runner.calls, 1);
    expect(
      container.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state,
      FeatureState.unverified,
    );
  });

  test('an unfinished probe is inconclusive, is not cached and is not a failure', () async {
    final (container, runner) = await _setup();
    runner.unfinished = {Probe.webCodecsAudioOpus};
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.videoEncoder);
    expect(
      container.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state,
      FeatureState.inconclusive,
    );
    runner.unfinished = {};
    await c.ensure(Feature.videoEncoder);
    expect(runner.calls, 2);
    expect(
      container.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state,
      FeatureState.unverified,
    );
  });

  test('a missing probe makes only its feature unavailable, and retry replaces the cached result', () async {
    final (container, runner) = await _setup();
    runner.results = {Probe.webCodecsVideoH264: true};
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.videoEncoder);
    var state = container.read(capabilityControllerProvider);
    expect(state.resolution(Feature.videoEncoder).state, FeatureState.unavailable);
    expect(state.resolution(Feature.hybrid).state, FeatureState.unverified);
    runner.results = {Probe.webCodecsVideoH264: true, Probe.webCodecsAudioOpus: true};
    await c.retry(Feature.videoEncoder);
    state = container.read(capabilityControllerProvider);
    expect(state.resolution(Feature.videoEncoder).state, FeatureState.unverified);
    expect(runner.calls, 2);
  });

  test('a runner that throws leaves the feature inconclusive', () async {
    final (container, _) = await _setup();
    final failing = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        probeRunnerProvider.overrideWithValue(() async => throw StateError('boom')),
        selfTestCasesProvider.overrideWithValue(const []),
        modelPackReadyProvider.overrideWithValue(false),
      ],
    );
    addTearDown(failing.dispose);
    await failing.read(capabilityControllerProvider.notifier).ensure(Feature.videoEncoder);
    expect(
      failing.read(capabilityControllerProvider).resolution(Feature.videoEncoder).state,
      FeatureState.inconclusive,
    );
    container.dispose();
  });
}
