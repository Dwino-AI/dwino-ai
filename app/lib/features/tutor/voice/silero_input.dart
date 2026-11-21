// Model input framing of Silero VAD (Requirement 22.14, Property 8). Pure Dart.
import 'dart:typed_data';

/// Builds `input [1, 576]`: the last [contextSize] samples of the previous input followed by the new 512 samples.
/// After each run the context becomes the last 64 samples of the input just built, as in the reference.
class SileroInput {
  static const int windowSize = 512;
  static const int contextSize = 64;
  static const int inputSize = contextSize + windowSize;

  final Float32List _input = Float32List(inputSize);

  /// Returns the shared input buffer filled for [window]. It stays valid until the next call.
  Float32List frame(Float32List window) {
    assert(window.length == windowSize);
    // `_input[0..64)` already holds the previous context (zeros at the start).
    _input.setRange(contextSize, inputSize, window);
    return _input;
  }

  /// Keeps the last 64 samples of the input as the next context. Call after the model ran on [frame].
  void commit() => _input.setRange(0, contextSize, _input, inputSize - contextSize);

  void reset() => _input.fillRange(0, inputSize, 0);
}
