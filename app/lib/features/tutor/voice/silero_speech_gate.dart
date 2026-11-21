// Speech decision over Silero probabilities (Requirement 22.1, 22.14). Pure Dart.
//
// The branches follow the reference `VADIterator`: a start when the probability reaches the threshold, and an end
// only after the probability stayed below the negative threshold for the whole minimum silence.

sealed class SpeechEvent {
  /// Sample index (at the capture rate) counted from the first window the gate saw.
  final int sample;
  const SpeechEvent(this.sample);
}

/// Speech has lasted at least `minSpeechMs`. [sample] is where the voiced run began.
final class SpeechStart extends SpeechEvent {
  const SpeechStart(super.sample);
}

/// The probability stayed low for `minSilenceMs`. [sample] is where the silence began.
final class SpeechEnd extends SpeechEvent {
  const SpeechEnd(super.sample);
}

class SileroSpeechGate {
  final double threshold;
  final double negativeThreshold;
  final int _minSpeechSamples;
  final int _minSilenceSamples;
  final int windowSamples;

  SileroSpeechGate({
    this.threshold = 0.5,
    int minSpeechMs = 250,
    int minSilenceMs = 1000,
    int sampleRate = 16000,
    this.windowSamples = 512,
  }) : negativeThreshold = _negative(threshold),
       _minSpeechSamples = sampleRate * minSpeechMs ~/ 1000,
       _minSilenceSamples = sampleRate * minSilenceMs ~/ 1000;

  static double _negative(double t) => (t - 0.15) > 0.01 ? t - 0.15 : 0.01;

  bool _triggered = false;
  int _current = 0;
  int _voiced = 0;
  int _voicedStart = 0;
  int? _tempEnd;

  bool get triggered => _triggered;

  /// Samples of speech in the current run (for the 300 ms barge-in rule), 0 when not triggered.
  int get voicedSamples => _triggered ? _current - _voicedStart : _voiced;

  /// Feeds the probability of the next window. Returns an event or null.
  SpeechEvent? accept(double probability) {
    _current += windowSamples;
    final voiced = probability >= threshold;

    if (!_triggered) {
      if (voiced) {
        if (_voiced == 0) _voicedStart = _current - windowSamples;
        _voiced += windowSamples;
        if (_voiced >= _minSpeechSamples) {
          _triggered = true;
          _tempEnd = null;
          return SpeechStart(_voicedStart);
        }
      } else if (probability < negativeThreshold) {
        _voiced = 0;
      }
      return null;
    }

    if (voiced) {
      _tempEnd = null;
      return null;
    }
    if (probability < negativeThreshold) {
      _tempEnd ??= _current - windowSamples;
      if (_current - _tempEnd! >= _minSilenceSamples) {
        final end = _tempEnd!;
        _triggered = false;
        _tempEnd = null;
        _voiced = 0;
        return SpeechEnd(end);
      }
    }
    return null;
  }

  /// Clears the state, for a new microphone session. The model state is reset separately.
  void reset() {
    _triggered = false;
    _current = 0;
    _voiced = 0;
    _voicedStart = 0;
    _tempEnd = null;
  }
}
