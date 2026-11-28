// A passed Self_Test is never repeated; a failed one runs again at every use; a model's test runs only when asked
// (the setup after the download, a Retry), and a session only reads the stored pass.
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show Flag;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/features/tutor/voice/voice_models.dart' show kVadFileId;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

class _VadCase extends SelfTestCase {
  bool pass;
  int runs = 0;
  int resets = 0;
  _VadCase({this.pass = true});

  @override
  Feature get feature => Feature.vad;

  @override
  bool get needsModel => true;

  @override
  Future<Verdict> run() async {
    runs++;
    return pass ? const Verdict.pass() : const Verdict.fail('separation');
  }

  @override
  Future<void> reset() async => resets++;
}

class _FakePack extends ModelPackState {
  @override
  Map<String, FileState> build() => const {};
}

Future<ProviderContainer> _container(_VadCase vad, {FileStatus vadFile = FileStatus.ready}) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
      probeRunnerProvider.overrideWithValue(() async => const ProbeSnapshot(platform: _web, results: {})),
      selfTestCasesProvider.overrideWithValue([vad]),
      modelPackReadyProvider.overrideWithValue(false),
      modelPackStateProvider.overrideWith(_FakePack.new),
      flagEnabledProvider(Flag.selfTestRefresh).overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  container.read(modelPackStateProvider.notifier).state = {kVadFileId: FileState(vadFile)};
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PackageInfo.setMockInitialValues(
    appName: 'dwino',
    packageName: 'ai.dwino',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a pass is not repeated in the run, nor in a later run', () async {
    final vad = _VadCase();
    final first = await _container(vad);
    final c = first.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.vad);
    await c.ensure(Feature.vad);
    expect(vad.runs, 1);
    // A new run (a new container) with the same preferences reuses the stored pass.
    final second = await _container(vad);
    await second.read(capabilityControllerProvider.notifier).ensure(Feature.vad);
    expect(vad.runs, 1);
    expect(second.read(capabilityControllerProvider).outcomes[Feature.vad]?.passed, isTrue);
  });

  test('a failure runs again, from scratch, at every use, and is not stored', () async {
    final vad = _VadCase(pass: false);
    final container = await _container(vad);
    final c = container.read(capabilityControllerProvider.notifier);
    await c.ensure(Feature.vad);
    await c.ensure(Feature.vad);
    await c.ensure(Feature.vad);
    expect(vad.runs, 3);
    expect(vad.resets, 2, reason: 'the case forgets its cached open failure before each new try');
    // Once it passes, it stays passed.
    vad.pass = true;
    await c.ensure(Feature.vad);
    await c.ensure(Feature.vad);
    expect(vad.runs, 4);
    expect(container.read(capabilityControllerProvider).outcomes[Feature.vad]?.passed, isTrue);
  });

  test('a finished download alone runs no test: the setup runs it once every file is stored', () async {
    final vad = _VadCase();
    final container = await _container(vad, vadFile: FileStatus.missing);
    container.read(capabilityControllerProvider.notifier).watchModelDownloads();
    final pack = container.read(modelPackStateProvider.notifier);
    pack.state = {kVadFileId: const FileState(FileStatus.downloading)};
    pack.state = {kVadFileId: const FileState(FileStatus.verifying)};
    pack.state = {kVadFileId: const FileState(FileStatus.ready)};
    await pumpEventQueue();
    expect(vad.runs, 0);
    await container.read(capabilityControllerProvider.notifier).retry(Feature.vad);
    expect(vad.runs, 1);
    expect(container.read(capabilityControllerProvider).resolution(Feature.vad).usable, isTrue);
  });

  test('restore never runs the test: it uses a stored pass, else the feature stays unverified', () async {
    final vad = _VadCase();
    final first = await _container(vad);
    await first.read(capabilityControllerProvider.notifier).restore(Feature.vad);
    expect(vad.runs, 0);
    expect(first.read(capabilityControllerProvider).resolution(Feature.vad).state, FeatureState.unverified);
    expect(first.read(capabilityControllerProvider).checking, isEmpty);
    await first.read(capabilityControllerProvider.notifier).retry(Feature.vad);
    expect(vad.runs, 1);
    // A later run (a session opening) finds the stored pass without testing.
    final second = await _container(vad);
    await second.read(capabilityControllerProvider.notifier).restore(Feature.vad);
    expect(vad.runs, 1);
    expect(second.read(capabilityControllerProvider).resolution(Feature.vad).usable, isTrue);
  });

  test('a stored pass of an older file does not count for a new download', () async {
    final vad = _VadCase();
    final first = await _container(vad);
    await first.read(capabilityControllerProvider.notifier).ensure(Feature.vad);
    expect(vad.runs, 1);
    final second = await _container(vad, vadFile: FileStatus.verifying);
    final c = second.read(capabilityControllerProvider.notifier)..watchModelDownloads();
    second.read(modelPackStateProvider.notifier).state = {kVadFileId: const FileState(FileStatus.ready)};
    await pumpEventQueue();
    await c.restore(Feature.vad);
    expect(second.read(capabilityControllerProvider).resolution(Feature.vad).usable, isFalse);
    await c.ensure(Feature.vad);
    expect(vad.runs, 2, reason: 'the new file is tested, not served from the old pass');
  });

  test('without the model the VAD test does not run', () async {
    final vad = _VadCase();
    final container = await _container(vad, vadFile: FileStatus.missing);
    await container.read(capabilityControllerProvider.notifier).ensure(Feature.vad);
    expect(vad.runs, 0);
  });
}
