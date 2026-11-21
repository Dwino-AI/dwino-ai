// Verdicts of the Self_Tests (Requirement 32.9, Property 58). Pure Dart.
//
// Each judge takes the raw output of a feature run on fixed input and rejects degenerate output: a model that loads
// and runs but returns nothing useful.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// A verdict with a short diagnostic code (never content).
class Verdict {
  final bool passed;
  final String code;
  const Verdict.pass() : passed = true, code = 'ok';
  const Verdict.fail(this.code) : passed = false;
}

abstract final class SelfTestJudges {
  /// Embeddings of three fixed strings: `[a, similarToA, different]`.
  ///
  /// Rejects a non-finite, all-zero or constant vector, identical vectors for different strings, and a similar pair
  /// that is not closer than the dissimilar pair.
  static Verdict embeddings(List<List<double>> vectors) {
    if (vectors.length != 3) return const Verdict.fail('count');
    final dim = vectors[0].length;
    if (dim == 0) return const Verdict.fail('empty');
    for (final v in vectors) {
      if (v.length != dim) return const Verdict.fail('dimension');
      if (v.any((x) => !x.isFinite)) return const Verdict.fail('non_finite');
      if (v.every((x) => x == 0)) return const Verdict.fail('all_zero');
      if (v.every((x) => x == v[0])) return const Verdict.fail('constant');
    }
    bool same(List<double> a, List<double> b) {
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }

    if (same(vectors[0], vectors[1]) || same(vectors[0], vectors[2]) || same(vectors[1], vectors[2])) {
      return const Verdict.fail('identical');
    }
    final similar = cosine(vectors[0], vectors[1]);
    final different = cosine(vectors[0], vectors[2]);
    if (!(similar > different)) return const Verdict.fail('ranking');
    return const Verdict.pass();
  }

  static double cosine(List<double> a, List<double> b) {
    var dot = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    if (na == 0 || nb == 0) return 0;
    return dot / (math.sqrt(na) * math.sqrt(nb));
  }

  /// Synthesised speech: audible (RMS at or above [rmsFloor]), a duration within `[minRatio, maxRatio]` times the
  /// expected duration, finite and not constant.
  static Verdict audio(
    List<double> samples, {
    required int sampleRate,
    required double expectedSeconds,
    required double rmsFloor,
    required double minRatio,
    required double maxRatio,
  }) {
    if (samples.isEmpty || sampleRate <= 0 || expectedSeconds <= 0) return const Verdict.fail('empty');
    var sumSquares = 0.0;
    var first = samples[0];
    var constant = true;
    for (final s in samples) {
      if (!s.isFinite) return const Verdict.fail('non_finite');
      sumSquares += s * s;
      if (s != first) constant = false;
    }
    if (constant) return const Verdict.fail('constant');
    final rms = math.sqrt(sumSquares / samples.length);
    if (rms < rmsFloor) return const Verdict.fail('silent');
    final ratio = (samples.length / sampleRate) / expectedSeconds;
    if (ratio < minRatio || ratio > maxRatio) return const Verdict.fail('duration');
    return const Verdict.pass();
  }

  /// VAD on a speech clip and a silence clip: the speech probability must exceed the silence probability by at
  /// least [separation].
  static Verdict vad(double speechProbability, double silenceProbability, {required double separation}) {
    if (!_probability(speechProbability) || !_probability(silenceProbability)) return const Verdict.fail('range');
    if (speechProbability - silenceProbability < separation) return const Verdict.fail('separation');
    return const Verdict.pass();
  }

  /// Turn_Detector output: finite and in `[0, 1]`.
  static Verdict turnDetector(double probability) =>
      _probability(probability) ? const Verdict.pass() : const Verdict.fail('range');

  static bool _probability(double p) => p.isFinite && p >= 0 && p <= 1;

  /// A valid MP4: non-empty, starts with an `ftyp` box, the top-level boxes tile the file exactly, and both a `moov`
  /// and an `mdat` box exist.
  static Verdict mp4(Uint8List bytes) {
    if (bytes.isEmpty) return const Verdict.fail('empty');
    if (bytes.length < 16) return const Verdict.fail('short');
    final data = ByteData.sublistView(bytes);
    var offset = 0;
    var index = 0;
    var hasMoov = false, hasMdat = false;
    while (offset < bytes.length) {
      if (offset + 8 > bytes.length) return const Verdict.fail('truncated');
      var size = data.getUint32(offset);
      final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
      if (index == 0 && type != 'ftyp') return const Verdict.fail('no_ftyp');
      if (!RegExp(r'^[\x20-\x7e]{4}$').hasMatch(type)) return const Verdict.fail('box_type');
      if (size == 0) {
        size = bytes.length - offset; // The last box runs to the end of the file.
      } else if (size == 1) {
        if (offset + 16 > bytes.length) return const Verdict.fail('truncated');
        final big = data.getUint64(offset + 8);
        if (big > bytes.length - offset) return const Verdict.fail('size');
        size = big;
      }
      if (size < 8 || offset + size > bytes.length) return const Verdict.fail('size');
      if (type == 'moov') hasMoov = true;
      if (type == 'mdat') hasMdat = true;
      offset += size;
      index++;
    }
    if (!hasMoov || !hasMdat) return const Verdict.fail('missing_box');
    return const Verdict.pass();
  }

  /// Hybrid inference: the reply must be a JSON object that has every key of the requested schema.
  static Verdict json(String text, {Set<String> requiredKeys = const {}}) {
    try {
      final value = jsonDecode(text);
      if (value is! Map) return const Verdict.fail('not_object');
      if (!requiredKeys.every(value.containsKey)) return const Verdict.fail('keys');
      return const Verdict.pass();
    } on FormatException {
      return const Verdict.fail('not_json');
    }
  }
}
