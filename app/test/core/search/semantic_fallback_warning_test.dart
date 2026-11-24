// Keyword fallback and the once-per-device warning (spec: startup-loading-and-browser-capability-rework, task 3.11,
// design Property 6).
import 'dart:io';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/search/embedder_providers.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

void main() {
  late Directory dir;
  late SqliteRetrievalIndex index;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('semantic_fallback_warning_test');
    index = await SqliteRetrievalIndex.open('u1', directory: dir.path);
  });
  tearDown(() async {
    await index.close();
    dir.deleteSync(recursive: true);
  });

  Future<(ProviderContainer, RetrievalService)> setup({
    required bool webGpu,
    bool inconclusive = false,
    bool alreadySeen = false,
  }) async {
    SharedPreferences.setMockInitialValues({if (alreadySeen) 'device.semanticFallbackWarningSeen.v1': true});
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        probeRunnerProvider.overrideWithValue(
          () async => ProbeSnapshot(
            platform: _web,
            results: {Probe.webGpu: webGpu},
            inconclusive: inconclusive ? {Probe.webGpu} : {},
          ),
        ),
        selfTestCasesProvider.overrideWithValue(const []),
        modelPackReadyProvider.overrideWithValue(false),
        flagEnabledProvider(Flag.semanticSearch).overrideWithValue(true),
        embeddingVersionProvider.overrideWithValue('m1'),
        retrievalIndexProvider.overrideWith((ref) async => index),
      ],
    );
    addTearDown(container.dispose);
    final service = (await container.read(retrievalServiceProvider.future))!;
    return (container, service);
  }

  test('defaults to false, persists under its key and is set by markSemanticFallbackWarningSeen', () async {
    final (container, _) = await setup(webGpu: false);
    final c = container.read(devicePreferencesControllerProvider.notifier);
    expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isFalse);
    await c.markSemanticFallbackWarningSeen();
    expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isTrue);
    expect(container.read(sharedPreferencesProvider).getBool('device.semanticFallbackWarningSeen.v1'), isTrue);
  });

  test('an agent search falls back silently and never sets the flag, even when it runs first', () async {
    final (container, service) = await setup(webGpu: false);
    final results = await service.search('cat', origin: SearchOrigin.agent);
    expect(results.match, MatchKind.keyword);
    expect(container.read(semanticFallbackWarningProvider), isFalse);
    expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isFalse);
  });

  test('the first user search warns once, later user searches do not, and the flag stays set', () async {
    final (container, service) = await setup(webGpu: false);
    await service.search('cat', origin: SearchOrigin.agent);
    await service.search('cat', origin: SearchOrigin.user);
    expect(container.read(semanticFallbackWarningProvider), isTrue);
    expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isTrue);
    container.read(semanticFallbackWarningProvider.notifier).dismiss();
    await service.search('cat', origin: SearchOrigin.user);
    expect(container.read(semanticFallbackWarningProvider), isFalse);
  });

  test('an inconclusive probe is not "no adapter" and shows no warning', () async {
    final (container, service) = await setup(webGpu: false, inconclusive: true);
    await service.search('cat', origin: SearchOrigin.user);
    expect(container.read(semanticFallbackWarningProvider), isFalse);
    expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isFalse);
  });

  test('defaults to false without a stored value and reads a stored true', () async {
    final (fresh, _) = await setup(webGpu: false);
    expect(fresh.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isFalse);
    final (seen, _) = await setup(webGpu: false, alreadySeen: true);
    expect(seen.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, isTrue);
  });

  // Property 6: the warning is shown exactly for a user search, an unavailable adapter and an unset flag, and the
  // flag is then set. An agent search never warns and never sets the flag. Inconclusive and available never warn.
  for (final probe in ['unavailable', 'inconclusive', 'available']) {
    for (final alreadySeen in [false, true]) {
      for (final origin in SearchOrigin.values) {
        test('probe $probe, flag seen=$alreadySeen, origin ${origin.name}', () async {
          final (container, service) = await setup(
            webGpu: probe == 'available',
            inconclusive: probe == 'inconclusive',
            alreadySeen: alreadySeen,
          );
          final results = await service.search('cat', origin: origin);
          final warns = origin == SearchOrigin.user && probe == 'unavailable' && !alreadySeen;
          expect(container.read(semanticFallbackWarningProvider), warns);
          expect(container.read(devicePreferencesControllerProvider).semanticFallbackWarningSeen, alreadySeen || warns);
          // No embedder is installed here, so every search is keyword search; none throws.
          expect(results.match, MatchKind.keyword);
          // After a user search, or with the flag already set, a later run shows none.
          if (origin == SearchOrigin.agent && !alreadySeen) return;
          container.read(semanticFallbackWarningProvider.notifier).dismiss();
          await service.search('cat', origin: SearchOrigin.user);
          expect(container.read(semanticFallbackWarningProvider), false);
        });
      }
    }
  }
}
