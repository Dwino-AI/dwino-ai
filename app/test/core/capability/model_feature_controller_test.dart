// Properties 9 and 10 (spec: onboarding-age-and-on-device-model-fixes, task 3.4): Self_Tests of a model feature run
// only with the model installed, never cache a non-verdict, and Retry shows a busy state and a report.
// **Validates: Requirements 2.8, 2.11, 2.12, 3.8**
import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show Flag;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/search/text_embedder.dart' show kEmbeddingModelFileId;
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

class _FakePack extends ModelPackState {
  @override
  Map<String, FileState> build() => const {};
}

class _ModelCase extends SelfTestCase {
  int runs = 0;
  int resets = 0;
  Object? failure;
  Completer<void>? gate;

  @override
  Feature get feature => Feature.retrieval;

  @override
  bool get needsModel => true;

  @override
  Future<void> reset() async => resets++;

  @override
  Future<Verdict> run() async {
    runs++;
    await gate?.future;
    final f = failure;
    if (f != null) throw f;
    return const Verdict.pass();
  }
}

Future<(ProviderContainer, _ModelCase)> _setup() async {
  SharedPreferences.setMockInitialValues({});
  final testCase = _ModelCase();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      probeRunnerProvider.overrideWithValue(
        () async => const ProbeSnapshot(
          platform: _web,
          results: {Probe.webGpu: true, Probe.embedderSupported: true},
          inconclusive: {},
        ),
      ),
      selfTestCasesProvider.overrideWithValue([testCase]),
      modelPackReadyProvider.overrideWithValue(false),
      modelPackStateProvider.overrideWith(_FakePack.new),
      flagEnabledProvider(Flag.selfTestRefresh).overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  return (container, testCase);
}

void _setFile(ProviderContainer c, FileStatus status) {
  c.read(modelPackStateProvider.notifier).state = {kEmbeddingModelFileId: FileState(status)};
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PackageInfo.setMockInitialValues(
    appName: 'dwino',
    packageName: 'ai.dwino',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );

  test('the Self_Test is skipped without the model, then runs by itself once the file is ready', () async {
    final (container, testCase) = await _setup();
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.retrieval);
    await c.ensure(Feature.retrieval);
    expect(testCase.runs, 0);
    expect(container.read(capabilityControllerProvider).outcomes, isEmpty);
    _setFile(container, FileStatus.downloading);
    await _settle();
    expect(testCase.runs, 0);
    _setFile(container, FileStatus.ready);
    await _settle();
    expect(testCase.runs, 1);
    expect(container.read(capabilityControllerProvider).resolution(Feature.retrieval).state, FeatureState.available);
  });

  test('removing the model drops the outcome and the verdict and calls reset', () async {
    final (container, testCase) = await _setup();
    _setFile(container, FileStatus.ready);
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.retrieval);
    expect(testCase.runs, 1);
    expect(container.read(capabilityControllerProvider).outcomes[Feature.retrieval]?.passed, isTrue);
    _setFile(container, FileStatus.missing);
    await _settle();
    expect(container.read(capabilityControllerProvider).outcomes[Feature.retrieval], isNull);
    expect(testCase.resets, 1);
    // Installing it again evaluates again without user action.
    _setFile(container, FileStatus.ready);
    await _settle();
    expect(testCase.runs, 2);
  });

  test('an error becomes could-not-verify with its code and is not cached; retry runs again', () async {
    final (container, testCase) = await _setup();
    _setFile(container, FileStatus.ready);
    testCase.failure = const SelfTestFailure('open_failed');
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.retrieval);
    final resolution = container.read(capabilityControllerProvider).resolution(Feature.retrieval);
    expect(resolution.state, FeatureState.inconclusive);
    expect(resolution.reason, 'open_failed');
    expect(CapabilityResolver.announceable({Feature.retrieval: resolution}), isEmpty);
    testCase.failure = null;
    await c.retry(Feature.retrieval);
    expect(testCase.runs, 2);
    expect(testCase.resets, 1);
    expect(container.read(capabilityControllerProvider).resolution(Feature.retrieval).state, FeatureState.available);
  });

  test('retry is busy while it runs and publishes a report even when the result is unchanged', () async {
    final (container, testCase) = await _setup();
    _setFile(container, FileStatus.ready);
    testCase.failure = const SelfTestFailure('open_failed');
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.retrieval);
    testCase.gate = Completer<void>();
    final running = c.retry(Feature.retrieval);
    await _settle();
    expect(container.read(capabilityControllerProvider).checking, contains(Feature.retrieval));
    testCase.gate!.complete();
    await running;
    final state = container.read(capabilityControllerProvider);
    expect(state.checking, isEmpty);
    expect(state.reports[Feature.retrieval]?.reasonCode, 'open_failed');
    expect(state.resolution(Feature.retrieval).state, FeatureState.inconclusive);
  });
}
