import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/utils/web_runtimes.dart';
import 'package:dwino_ai/core/models/model_handle.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

class OnnxModelException implements Exception {
  /// `missing`, `inputs`, `outputs` or `load`. A code only.
  final String code;

  /// The original error behind a `load` failure.
  final Object? cause;
  const OnnxModelException(this.code, {this.cause});
  @override
  String toString() => 'OnnxModelException($code${cause == null ? '' : ', cause: ${cause.runtimeType}: $cause'})';
}

/// Opens a stored Model_Pack file as an ONNX session.
Future<OrtSession> openOnnxSession(ModelFileStore store, String fileId) async {
  if (!await store.hasFile(fileId)) throw const OnnxModelException('missing');
  try {
    await ensureOnnxRuntimeLoaded();
    final handle = await openModel(store, fileId);
    try {
      return await OnnxRuntime().createSession(handle.location);
    } finally {
      // The session exists, so the model has been fetched.
      await handle.release();
    }
  } on OnnxModelException {
    rethrow;
  } catch (e) {
    throw OnnxModelException('load', cause: e);
  }
}
