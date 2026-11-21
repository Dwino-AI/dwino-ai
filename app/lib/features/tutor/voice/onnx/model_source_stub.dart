/// A location `OnnxRuntime.createSession` can read for stored model bytes.
Future<String> modelLocationFromBytes(List<int> bytes) async => throw UnsupportedError('no model location');

void releaseModelLocation(String location) {}
