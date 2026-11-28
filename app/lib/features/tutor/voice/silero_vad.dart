// Silero VAD through flutter_onnxruntime (Requirement 22.1, 22.14, design "Silero VAD"). The decision logic lives
// in [SileroSpeechGate]; this file runs the model and serialises the windows.
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/onnx/int64_tensor.dart';
import 'package:dwino_ai/features/tutor/voice/onnx/onnx_loader.dart';
import 'package:dwino_ai/features/tutor/voice/silero_input.dart';
import 'package:dwino_ai/features/tutor/voice/silero_speech_gate.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

/// One model run per 512-sample window. Faked in tests.
abstract interface class VadModel {
  /// Speech probability of [window] (exactly 512 samples at 16 kHz).
  Future<double> probability(Float32List window);

  /// Forgets the recurrent state and the context, at the start of a microphone session.
  Future<void> reset();

  Future<void> dispose();
}

class SileroOnnxModel implements VadModel {
  static const List<String> _inputs = ['input', 'state', 'sr'];
  static const List<String> _outputs = ['output', 'stateN'];

  final OrtSession _session;
  final SileroInput _framing = SileroInput();
  OrtValue? _state;
  OrtValue? _sr;

  SileroOnnxModel._(this._session);

  /// Loads the session and checks the input and output names against the reference layout (decision A11).
  static Future<SileroOnnxModel> create(OrtSession session) async {
    if (!_inputs.every(session.inputNames.contains)) {
      await session.close();
      throw const OnnxModelException('inputs');
    }
    if (!_outputs.every(session.outputNames.contains)) {
      await session.close();
      throw const OnnxModelException('outputs');
    }
    final model = SileroOnnxModel._(session);
    await model.reset();
    return model;
  }

  @override
  Future<void> reset() async {
    await _state?.dispose();
    _state = await OrtValue.fromList(Float32List(2 * 1 * 128), [2, 1, 128]);
    // The sample rate is an int64 scalar; Int64List does not exist on the web.
    _sr ??= await int64Scalar(16000);
    _framing.reset();
  }

  @override
  Future<double> probability(Float32List window) async {
    final input = await OrtValue.fromList(Float32List.fromList(_framing.frame(window)), [1, SileroInput.inputSize]);
    Map<String, OrtValue>? outputs;
    try {
      outputs = await _session.run({'input': input, 'state': _state!, 'sr': _sr!});
      final probability = (await outputs['output']!.asFlattenedList()).first;
      // state = stateN, context = last 64 samples of the input.
      final next = outputs.remove('stateN')!;
      await _state?.dispose();
      _state = next;
      _framing.commit();
      return (probability as num).toDouble();
    } finally {
      await input.dispose();
      if (outputs != null) {
        for (final value in outputs.values) {
          await value.dispose();
        }
      }
    }
  }

  @override
  Future<void> dispose() async {
    await _state?.dispose();
    await _sr?.dispose();
    await _session.close();
  }
}

/// Runs windows through the model one at a time, in arrival order, and turns probabilities into speech events.
///
/// While a window is still running, newer windows wait in a queue; none is dropped, so the model state and the
/// gate see every window in order.
class VadPipeline {
  final VadModel model;
  final SileroSpeechGate gate;
  /// Called after each window the model ran without error, so runtime failures count only when they are in a row.
  final void Function()? onWindowOk;
  VadPipeline({required this.model, required this.gate, this.onWindowOk});

  final StreamController<SpeechEvent> _events = StreamController.broadcast();
  Future<void> _tail = Future.value();
  int _pending = 0;
  double lastProbability = 0;

  Stream<SpeechEvent> get events => _events.stream;

  /// Windows waiting for the model. The microphone side can read it to watch for overload.
  int get pending => _pending;

  /// Samples of speech in the current run, for the 300 ms barge-in rule.
  int get voicedSamples => gate.voicedSamples;

  /// Queues [window]; the caller may reuse its buffer at once because a copy is taken.
  void add(Float32List window) {
    final copy = Float32List.fromList(window);
    _pending++;
    _tail = _tail.then((_) async {
      try {
        lastProbability = await model.probability(copy);
        onWindowOk?.call();
        final event = gate.accept(lastProbability);
        if (event != null && !_events.isClosed) _events.add(event);
      } catch (error) {
        if (!_events.isClosed) _events.addError(error);
      } finally {
        _pending--;
      }
    });
  }

  /// Waits until every queued window is processed.
  Future<void> drain() => _tail;

  Future<void> reset() async {
    await _tail;
    gate.reset();
    await model.reset();
  }

  Future<void> close() async {
    await _tail;
    await _events.close();
  }
}
