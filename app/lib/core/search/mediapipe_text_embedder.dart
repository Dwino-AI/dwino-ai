// `UniversalEmbedder.embedText` of `mediapipe_retrieval` is the only part of that package the app uses: the model
// comes from our own model store, and the index, the vectors and the ranking are ours (design A9).
import 'dart:typed_data';

import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:mediapipe_retrieval/mediapipe_retrieval.dart';

class MediapipeTextEmbedder implements TextEmbedder {
  final UniversalEmbedder _embedder;
  MediapipeTextEmbedder._(this._embedder);

  /// Opens the model at [modelPath] (native) or from [modelBytes] (web, where the store has no path).
  static Future<MediapipeTextEmbedder> open({String? modelPath, Uint8List? modelBytes}) async {
    if (modelPath == null && modelBytes == null) throw ArgumentError('a model path or bytes are required');
    final embedder = await UniversalEmbedder.create(
      UniversalEmbedderOptions(modelPath: modelPath, modelBytes: modelBytes),
    );
    return MediapipeTextEmbedder._(embedder);
  }

  @override
  Future<Float32List> embed(String text) async {
    final result = await _embedder.embedText(text);
    final vector = result.embeddings.isEmpty ? null : result.embeddings.first.floatEmbedding;
    if (vector == null) throw StateError('no_float_embedding');
    return Float32List.fromList(vector);
  }

  @override
  Future<void> dispose() => _embedder.dispose();
}
