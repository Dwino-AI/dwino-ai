@TestOn('chrome')
@Timeout(Duration(minutes: 5))
library;

// Bug condition exploration, browser part (spec: onboarding-age-and-on-device-model-fixes, task 1, issues C, D, E, F).
// These tests encode the EXPECTED behavior and are meant to FAIL on the unfixed code.
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/web_hybrid_bridge.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/store/model_store_web.dart';
import 'package:dwino_ai/core/search/mediapipe_text_embedder.dart';
import 'package:dwino_ai/features/tutor/speech/speech_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediapipe_retrieval/mediapipe_retrieval.dart' show queryUniversalEmbedderCapabilities;

import '../core/models/fake_fetcher.dart';

void main() {
  test('C (delegate): the embedder opens with a delegate the browser supports, not the CPU default', () async {
    Object? error;
    try {
      final delegates = (await queryUniversalEmbedderCapabilities()).supportedDelegates;
      await MediapipeTextEmbedder.open(modelPath: 'blob:http://localhost/does-not-exist', delegate: delegates.first);
    } catch (e) {
      error = e;
    }
    // A missing model may fail in any way except by the refusal of the CPU delegate. (The refusal text also names
    // a missing WebGPU adapter, which a headless browser has, so the check looks at the delegate wording only.)
    expect(error.toString(), isNot(contains('CPU delegate')), reason: 'error was: $error');
  });

  test('E: a Phonon file installed in a store without paths is opened from the store', () async {
    final store = MemoryModelFileStore();
    final sink = await store.openPart(kPhononFileId, append: false);
    await sink.add(Uint8List(64));
    await sink.close();
    await store.commit(kPhononFileId);
    final container = ProviderContainer(overrides: [modelFileStoreProvider.overrideWith((ref) async => store)]);
    addTearDown(container.dispose);

    Object? error;
    try {
      await container.read(localTtsOpenerProvider)();
    } catch (e) {
      error = e;
    }
    // Opening the 64 zero bytes may fail inside the engine. It must not fail as "not installed".
    expect(error.toString(), isNot(contains('local_tts_not_installed')));
  });

  test('F: a new WebHybridBridge reports unknown, not unsupported, before refresh', () {
    final bridge = WebHybridBridge(sdkVersion: () => '0.0.0');
    expect(bridge.status, isNot(isA<HybridUnsupported>()));
  });

  test('D: verifying a 32 MB file keeps the main thread free (longest blocked time under 250 ms)', () async {
    const size = 32 * 1024 * 1024;
    final source = Uint8List(size);
    final random = Random(1);
    for (var i = 0; i < size; i += 4096) {
      source[i] = random.nextInt(256);
    }
    final digest = sha256.convert(source).toString();
    // The browser's own store (OPFS, then Cache Storage), so the check covers the real verification path.
    final store = FallbackModelFileStore(OpfsModelFileStore(), CacheStorageModelFileStore());
    await store.delete('big.bin');
    final downloader = ModelDownloader(
      store: store,
      fetcher: FakeFetcher(source, chunkSize: 1024 * 1024),
    );
    final spec = ModelSpec(
      id: 'big.bin',
      url: Uri.parse('https://example.test/big.bin'),
      sha256: digest,
      sizeBytes: size,
    );

    var longest = Duration.zero;
    var last = DateTime.now();
    var verifying = false;
    final ticker = Timer.periodic(const Duration(milliseconds: 20), (_) {
      final now = DateTime.now();
      if (verifying && now.difference(last) > longest) longest = now.difference(last);
      last = now;
    });
    final outcome = await downloader.download(
      spec,
      onVerifying: () {
        verifying = true;
        last = DateTime.now();
      },
    );
    // A blocked main thread runs no timer tick, so the time since the last tick is the blocked time.
    final blocked = DateTime.now().difference(last);
    if (blocked > longest) longest = blocked;
    ticker.cancel();
    expect(outcome, isA<DownloadReady>(), reason: outcome is DownloadFailed ? outcome.code : null);
    expect(longest.inMilliseconds, lessThan(250), reason: 'main thread was blocked for $longest while verifying');
  });
}
