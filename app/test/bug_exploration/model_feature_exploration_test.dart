// Bug condition exploration (spec: onboarding-age-and-on-device-model-fixes, task 1, issues C, G).
// These tests encode the EXPECTED behavior and are meant to FAIL on the unfixed code.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show Flag;
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/search/embedder_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/search/text_embedder.dart' show kEmbeddingModelFileId;
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

class _MissingModelCase extends SelfTestCase {
  int runs = 0;
  Completer<void>? gate;
  @override
  Feature get feature => Feature.retrieval;
  @override
  bool get needsModel => true;

  @override
  Future<Verdict> run() async {
    runs++;
    await gate?.future;
    throw StateError('embedding_model_not_installed');
  }
}

/// The Model_Pack state without a store: tests set the state of the embedding file directly.
class _FakePack extends ModelPackState {
  @override
  Map<String, FileState> build() => const {};
}

Future<(ProviderContainer, _MissingModelCase)> _setup({bool installed = false}) async {
  SharedPreferences.setMockInitialValues({});
  final testCase = _MissingModelCase();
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
  if (installed) {
    container.read(modelPackStateProvider.notifier).state = {kEmbeddingModelFileId: const FileState(FileStatus.ready)};
  }
  return (container, testCase);
}

/// Counts whole-file reads, the Dart-side model-sized `Uint8List` allocations of issue G.
class _CountingStore extends MemoryModelFileStore {
  int fileReads = 0;
  @override
  Future<Uint8List> readFile(String id) {
    fileReads++;
    return super.readFile(id);
  }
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
  group('C: semantic search before the embedding model is installed', () {
    test('probes available and the file missing: needs download, no Self_Test run, nothing unavailable', () async {
      final (container, testCase) = await _setup();
      await container.read(capabilityControllerProvider.notifier).ensure(Feature.retrieval);
      final state = container.read(capabilityControllerProvider).resolution(Feature.retrieval).state;

      // The unfixed enum calls "needs download" `modelMissing`.
      final status = decideSemanticStatus(
        SemanticStatusInputs(
          webKit: false,
          flagOn: true,
          modelListed: true,
          featureState: state,
          modelInstalled: false,
          modelDownloading: false,
          optedIn: true,
        ),
      );
      expect(status, SemanticStatus.modelMissing, reason: 'feature state was $state');
      expect(testCase.runs, 0, reason: 'a Self_Test must not run before the model is installed');
    });

    test('the missing-model error is not remembered as a conclusive result', () async {
      final (container, testCase) = await _setup();
      final c = container.read(capabilityControllerProvider.notifier);
      await c.ensure(Feature.retrieval);
      await c.ensure(Feature.retrieval);
      expect(testCase.runs, 0);
      expect(
        container.read(capabilityControllerProvider).outcomes[Feature.retrieval],
        isNull,
        reason: 'an error outcome of a missing model must not be stored',
      );
    });
  });

  group('E: retry', () {
    test('retry shows a checking state while it runs and a report afterwards', () async {
      final (container, testCase) = await _setup(installed: true);
      testCase.gate = Completer<void>();
      final c = container.read(capabilityControllerProvider.notifier);
      final running = c.retry(Feature.retrieval);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(capabilityControllerProvider).checking, contains(Feature.retrieval));
      testCase.gate!.complete();
      await running;
      final after = container.read(capabilityControllerProvider);
      expect(after.checking, isNot(contains(Feature.retrieval)));
      expect(after.reports[Feature.retrieval]?.reasonCode, 'error');
    });
  });

  group('G: duplicate model copies', () {
    test('opening the embedder does not read the whole model file into Dart memory', () async {
      final store = _CountingStore();
      final sink = await store.openPart(kEmbeddingModelFileId, append: false);
      await sink.add(Uint8List(1024));
      await sink.close();
      await store.commit(kEmbeddingModelFileId);
      final container = ProviderContainer(overrides: [modelFileStoreProvider.overrideWith((ref) async => store)]);
      addTearDown(container.dispose);

      try {
        await container.read(textEmbedderHolderProvider).get();
      } catch (_) {
        // The VM cannot open a model; only the reads count.
      }
      expect(store.fileReads, 0);
    });
  });
}
