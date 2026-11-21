import 'dart:typed_data';

/// Mono PCM16 WAV: decode to samples in [-1, 1) and encode back. Pure Dart.
class WavAudio {
  final int sampleRate;
  final Float32List samples;
  const WavAudio(this.sampleRate, this.samples);

  /// Reads a RIFF/WAVE file with one channel of 16-bit PCM. Throws [FormatException] otherwise.
  static WavAudio decode(Uint8List bytes) {
    if (bytes.length < 44) throw const FormatException('short');
    final data = ByteData.sublistView(bytes);
    String tag(int o) => String.fromCharCodes(bytes.sublist(o, o + 4));
    if (tag(0) != 'RIFF' || tag(8) != 'WAVE') throw const FormatException('not wav');
    int? rate;
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final id = tag(offset);
      final size = data.getUint32(offset + 4, Endian.little);
      final body = offset + 8;
      if (id == 'fmt ') {
        final format = data.getUint16(body, Endian.little);
        final channels = data.getUint16(body + 2, Endian.little);
        rate = data.getUint32(body + 4, Endian.little);
        final bits = data.getUint16(body + 14, Endian.little);
        if (format != 1 || channels != 1 || bits != 16) throw const FormatException('format');
      } else if (id == 'data') {
        if (rate == null) throw const FormatException('no fmt');
        final end = body + size > bytes.length ? bytes.length : body + size;
        final count = (end - body) ~/ 2;
        final out = Float32List(count);
        for (var i = 0; i < count; i++) {
          out[i] = data.getInt16(body + i * 2, Endian.little) / 32768.0;
        }
        return WavAudio(rate, out);
      }
      offset = body + size + (size.isOdd ? 1 : 0);
    }
    throw const FormatException('no data');
  }

  /// PCM16 WAV bytes of [samples] (clamped to [-1, 1]).
  static Uint8List encode(Float32List samples, int sampleRate) {
    final out = ByteData(44 + samples.length * 2);
    void tag(int o, String s) {
      for (var i = 0; i < 4; i++) {
        out.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    out.setUint32(4, 36 + samples.length * 2, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    out.setUint32(16, 16, Endian.little);
    out.setUint16(20, 1, Endian.little);
    out.setUint16(22, 1, Endian.little);
    out.setUint32(24, sampleRate, Endian.little);
    out.setUint32(28, sampleRate * 2, Endian.little);
    out.setUint16(32, 2, Endian.little);
    out.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    out.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      out.setInt16(44 + i * 2, v, Endian.little);
    }
    return out.buffer.asUint8List();
  }
}
