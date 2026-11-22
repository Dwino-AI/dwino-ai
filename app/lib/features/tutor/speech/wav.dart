// WAV bytes built in memory, so a synthesised chunk plays without a temporary file (design "Speech output"). Pure Dart.
import 'dart:typed_data';

/// Mono 16-bit PCM [pcm] (little endian) with a 44-byte WAV header.
Uint8List wavFromPcm16(Uint8List pcm, int sampleRate) {
  final out = Uint8List(44 + pcm.length);
  final h = ByteData.sublistView(out);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      out[at + i] = s.codeUnitAt(i);
    }
  }

  ascii(0, 'RIFF');
  h.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  h.setUint32(16, 16, Endian.little); // size of the fmt block
  h.setUint16(20, 1, Endian.little); // PCM
  h.setUint16(22, 1, Endian.little); // mono
  h.setUint32(24, sampleRate, Endian.little);
  h.setUint32(28, sampleRate * 2, Endian.little); // bytes per second
  h.setUint16(32, 2, Endian.little); // bytes per frame
  h.setUint16(34, 16, Endian.little); // bits per sample
  ascii(36, 'data');
  h.setUint32(40, pcm.length, Endian.little);
  out.setRange(44, out.length, pcm);
  return out;
}

/// Samples in -1 to 1 as 16-bit PCM bytes. Values outside the range are clipped.
Uint8List pcm16FromFloat(List<double> samples) {
  final out = Uint8List(samples.length * 2);
  final d = ByteData.sublistView(out);
  for (var i = 0; i < samples.length; i++) {
    final v = samples[i].isNaN ? 0.0 : samples[i].clamp(-1.0, 1.0);
    d.setInt16(i * 2, (v * 32767).round(), Endian.little);
  }
  return out;
}

/// How long [pcmBytes] of mono 16-bit audio play at [sampleRate].
Duration pcm16Duration(int pcmBytes, int sampleRate) =>
    Duration(microseconds: pcmBytes * Duration.microsecondsPerSecond ~/ (2 * sampleRate));
