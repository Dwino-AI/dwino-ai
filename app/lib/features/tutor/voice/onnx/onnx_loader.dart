import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/features/tutor/voice/onnx/model_source.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

class OnnxModelException implements Exception {
  /// `missing`, `inputs`, `outputs` or `load`. A code only.
  final String code;
  const OnnxModelException(this.code);
  @override
  String toString() => 'OnnxModelException($code)';
}

/// Opens a stored Model_Pack file as an ONNX session.
Future<OrtSession> openOnnxSession(ModelFileStore store, String fileId) async {
  if (!await store.hasFile(fileId)) throw const OnnxModelException('missing');
  final path = await store.pathOf(fileId);
  try {
    if (path != null) return await OnnxRuntime().createSession(path);
    final location = await modelLocationFromBytes(await store.readFile(fileId));
    try {
      return await OnnxRuntime().createSession(location);
    } finally {
      // onnxruntime-web has fetched the model by the time the session exists.
      releaseModelLocation(location);
    }
  } on OnnxModelException {
    rethrow;
  } catch (_) {
    throw const OnnxModelException('load');
  }
}
