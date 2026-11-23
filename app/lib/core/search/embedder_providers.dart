import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/search/embedder_self_test.dart';
import 'package:dwino_ai/core/search/mediapipe_text_embedder.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/search/embedder_providers.g.dart';

/// The embedder, opened from the model store on first use. Throws when the embedding model is not installed:
/// nothing is downloaded here, only an explicit user action does that.
@Riverpod(keepAlive: true)
EmbedderHolder textEmbedderHolder(Ref ref) {
  final holder = EmbedderHolder(() async {
    final store = await ref.read(modelFileStoreProvider.future);
    if (!await store.hasFile(kEmbeddingModelFileId)) throw StateError('embedding_model_not_installed');
    final path = kIsWeb ? null : await store.pathOf(kEmbeddingModelFileId);
    if (path != null) return MediapipeTextEmbedder.open(modelPath: path);
    return MediapipeTextEmbedder.open(modelBytes: await store.readFile(kEmbeddingModelFileId));
  });
  ref.onDispose(holder.reset);
  return holder;
}

/// The version of the vectors the installed manifest entry makes, or null when Remote_Config lists no embedding model.
@riverpod
String? embeddingVersion(Ref ref) {
  for (final spec in ref.watch(modelPackSpecsProvider)) {
    if (spec.id == kEmbeddingModelFileId) return embeddingModelVersion(spec.id, spec.sha256);
  }
  return null;
}

/// The embedder Self_Test. Without the model the case throws, which leaves semantic search unverified and uncached;
/// it runs again once the model is installed.
@Riverpod(keepAlive: true)
List<SelfTestCase> searchSelfTests(Ref ref) {
  final holder = ref.watch(textEmbedderHolderProvider);
  return [EmbedderSelfTest(open: holder.get)];
}
