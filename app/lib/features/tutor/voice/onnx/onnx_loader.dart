import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/model_handle.dart';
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
  try {
    final handle = await openModel(store, fileId);
    try {
      return await OnnxRuntime().createSession(handle.location);
    } finally {
      // The session exists, so the model has been fetched.
      await handle.release();
    }
  } on OnnxModelException {
    rethrow;
  } catch (_) {
    throw const OnnxModelException('load');
  }
}
