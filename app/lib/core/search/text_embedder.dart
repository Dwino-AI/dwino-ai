// Text embedding for semantic search (design A9). Pure Dart interface; the `mediapipe_retrieval` implementation sits
// in its own file so tests and the keyword path never load the plugin.
import 'dart:typed_data';

/// Id of the embedding model in the Remote_Config manifest (optional download, never started without a user action).
const String kEmbeddingModelFileId = 'embeddinggemma-2-text-vision-440m.litertlm';

/// The version of the vectors a model makes: the file id and the start of its checksum, so a model replaced in
/// Remote_Config refills the vectors (Requirement 33.9).
String embeddingModelVersion(String fileId, String sha256) =>
    '$fileId@${sha256.length > 12 ? sha256.substring(0, 12) : sha256}';

abstract interface class TextEmbedder {
  Future<Float32List> embed(String text);
  Future<void> dispose();
}

/// Opens an embedder once, on first use, and shares it. A failed open is not kept, so the next call tries again
/// (for example after the model finished downloading).
class EmbedderHolder {
  final Future<TextEmbedder> Function() _open;
  Future<TextEmbedder>? _task;

  EmbedderHolder(Future<TextEmbedder> Function() open) : _open = open;

  Future<TextEmbedder> get() => _task ??= _open().catchError((Object error) {
    _task = null;
    throw error;
  });

  /// Closes the open embedder, if any. The next [get] opens a new one.
  Future<void> reset() async {
    final task = _task;
    _task = null;
    if (task == null) return;
    try {
      await (await task).dispose();
    } catch (_) {
      // It never opened, or is already closed.
    }
  }
}
