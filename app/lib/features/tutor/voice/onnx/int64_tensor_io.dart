import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

Future<OrtValue> int64Scalar(int value) => OrtValue.fromList(Int64List.fromList([value]), const []);
