// Audio from just before speech was detected (Requirement 22.2). Pure Dart.
import 'dart:typed_data';

/// Ring buffer of the most recent [capacity] PCM16 samples (500 ms at 16 kHz by default), with no allocation per
/// write.
class PreRollBuffer {
  final int capacity;
  final Int16List _ring;
  int _head = 0; // Next write position.
  int _size = 0;

  PreRollBuffer({int sampleRate = 16000, Duration length = const Duration(milliseconds: 500)})
    : capacity = sampleRate * length.inMilliseconds ~/ 1000,
      _ring = Int16List(sampleRate * length.inMilliseconds ~/ 1000);

  int get length => _size;

  /// Appends PCM16 little-endian bytes. A trailing odd byte is ignored; the capture feeds whole samples.
  void addBytes(Uint8List pcm16) {
    final data = ByteData.sublistView(pcm16);
    for (var i = 0; i + 1 < pcm16.length; i += 2) {
      _write(data.getInt16(i, Endian.little));
    }
  }

  void addSamples(Int16List samples) {
    for (final s in samples) {
      _write(s);
    }
  }

  void _write(int sample) {
    _ring[_head] = sample;
    _head = (_head + 1) % capacity;
    if (_size < capacity) _size++;
  }

  /// The buffered samples, oldest first.
  Int16List snapshot() {
    final out = Int16List(_size);
    final start = (_head - _size + capacity) % capacity;
    for (var i = 0; i < _size; i++) {
      out[i] = _ring[(start + i) % capacity];
    }
    return out;
  }

  void clear() {
    _head = 0;
    _size = 0;
  }
}
