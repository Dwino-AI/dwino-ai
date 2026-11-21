import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// onnxruntime-web loads a model from a URL, so stored bytes become a blob URL.
Future<String> modelLocationFromBytes(List<int> bytes) async {
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final blob = web.Blob([data.toJS].toJS, web.BlobPropertyBag(type: 'application/octet-stream'));
  return web.URL.createObjectURL(blob);
}

void releaseModelLocation(String location) => web.URL.revokeObjectURL(location);
