// An int64 scalar tensor on every platform. flutter_onnxruntime builds int64 tensors from an Int64List, which the
// web compilers do not support, and its web plugin makes a BigInt64Array, which takes JS BigInt values only.
import 'package:dwino_ai/features/tutor/voice/onnx/int64_tensor_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/features/tutor/voice/onnx/int64_tensor_web.dart'
    as platform;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

/// A scalar (shape `[]`) int64 tensor holding [value].
Future<OrtValue> int64Scalar(int value) => platform.int64Scalar(value);
