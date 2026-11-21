// Exact-size windows from PCM of arbitrary chunking (Requirement 22.14, Property 8). Pure Dart.
import 'dart:typed_data';

/// Converts PCM16 little-endian bytes into windows of exactly [windowSize] Float32 samples in [-1, 1).
///
/// The window buffer is allocated once and reused: [onWindow] must consume it synchronously (copy it to keep it).
/// A chunk may end in the middle of a sample; the odd byte is carried over to the next call.
class Rechunker {
  final int windowSize;
  final Float32List _window;
  int _filled = 0;
  int? _pendingLowByte;

  Rechunker({this.windowSize = 512}) : _window = Float32List(windowSize);

  /// Total complete windows produced since creation.
  int windowsEmitted = 0;

  void addBytes(Uint8List pcm16, void Function(Float32List window) onWindow) {
    var i = 0;
    if (_pendingLowByte != null && pcm16.isNotEmpty) {
      _push(_pendingLowByte! | (pcm16[0] << 8), onWindow);
      _pendingLowByte = null;
      i = 1;
    }
    for (; i + 1 < pcm16.length; i += 2) {
      _push(pcm16[i] | (pcm16[i + 1] << 8), onWindow);
    }
    if (i < pcm16.length) _pendingLowByte = pcm16[i];
  }

  void addSamples(Int16List samples, void Function(Float32List window) onWindow) {
    for (final s in samples) {
      _push(s & 0xffff, onWindow);
    }
  }

  void _push(int unsigned16, void Function(Float32List window) onWindow) {
    final signed = unsigned16 >= 0x8000 ? unsigned16 - 0x10000 : unsigned16;
    _window[_filled++] = signed / 32768.0;
    if (_filled == windowSize) {
      _filled = 0;
      windowsEmitted++;
      onWindow(_window);
    }
  }

  /// Drops a partial window and a carried byte, at the start of a new microphone session.
  void reset() {
    _filled = 0;
    _pendingLowByte = null;
  }
}
