import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
// OrtValue.fromList picks int64 only for an Int64List, so the web plugin is called directly with a JS BigInt.
// ignore: implementation_imports
import 'package:flutter_onnxruntime/src/flutter_onnxruntime_platform_interface.dart';

Future<OrtValue> int64Scalar(int value) async {
  final big = globalContext.callMethod<JSBigInt>('BigInt'.toJS, value.toJS);
  final result = await FlutterOnnxruntimePlatform.instance.createOrtValue('int64', <Object?>[big], const []);
  return OrtValue.fromMap(result);
}
