import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/rechunker.dart';
import 'package:dwino_ai/features/tutor/voice/silero_input.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// Splits [bytes] at the cut points (clamped, sorted); the cuts may fall inside a 16-bit sample.
List<Uint8List> _split(Uint8List bytes, List<int> cuts) {
  final points = {for (final c in cuts) c.clamp(0, bytes.length)}.toList()..sort();
  final parts = <Uint8List>[];
  var start = 0;
  for (final p in [...points, bytes.length]) {
    if (p > start) parts.add(Uint8List.sublistView(bytes, start, p));
    start = p;
  }
  return parts;
}

Uint8List _pcm(List<int> samples) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  return data.buffer.asUint8List();
}

void main() {
  final samples = list(integer(min: -32768, max: 32767), minLength: 0, maxLength: 2500);
  final cuts = list(integer(min: 0, max: 5000), maxLength: 12);

  // Feature: dwino-ai-platform, Property 8: Silero input framing is independent of chunking
  property('Feature: dwino-ai-platform, Property 8: windows are the same for any chunking and number floor(n/512)', () {
    forAll(combine2(samples, cuts), (v) {
      final (pcm, cutPoints) = v;
      final bytes = _pcm(pcm);

      List<List<double>> run(List<Uint8List> chunks) {
        final r = Rechunker();
        final windows = <List<double>>[];
        for (final chunk in chunks) {
          r.addBytes(chunk, (w) => windows.add(w.toList())); // the buffer is reused, so copy
        }
        return windows;
      }

      final whole = run([bytes]);
      final chunked = run(_split(bytes, cutPoints));
      expect(whole.length, pcm.length ~/ 512);
      expect(chunked, whole);
      // Contents are the samples in order, scaled to [-1, 1).
      for (var w = 0; w < whole.length; w++) {
        for (var i = 0; i < 512; i++) {
          expect(whole[w][i], pcm[w * 512 + i] / 32768.0);
        }
      }
    });
  });

  property('Feature: dwino-ai-platform, Property 8: each model input is the previous 64 samples then 512 new ones', () {
    forAll(list(integer(min: -32768, max: 32767), minLength: 512, maxLength: 3000), (pcm) {
      final r = Rechunker();
      final framing = SileroInput();
      final windows = <Float32List>[];
      r.addBytes(_pcm(pcm), (w) => windows.add(Float32List.fromList(w)));
      var previous = Float32List(SileroInput.inputSize); // zeros before the first window
      for (final w in windows) {
        final input = framing.frame(w).toList();
        expect(input.length, 576);
        expect(input.sublist(0, 64), previous.sublist(512));
        expect(input.sublist(64), w);
        framing.commit();
        previous = Float32List.fromList(input);
      }
    });
  });
}
