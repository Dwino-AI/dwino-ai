// End-of-turn detection with Smart Turn v3.2 through flutter_onnxruntime (Requirement 22.3, 22.13).
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/onnx/onnx_loader.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn_input.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

/// Probability that the Student has finished speaking. Faked in tests.
abstract interface class TurnDetector {
  /// [audio] is mono PCM in [-1, 1) at [sampleRate]; the last 8 s are used.
  Future<double> probability(Float32List audio, {int sampleRate = SmartTurnInput.sampleRate});

  Future<void> dispose();
}

/// Smart Turn calls the turn complete at this probability or higher.
bool isTurnComplete(double probability, {double threshold = 0.5}) => probability >= threshold;

class SmartTurnOnnx implements TurnDetector {
  final OrtSession _session;
  final String _input;
  final String _output;
  SmartTurnOnnx._(this._session, this._input, this._output);

  static Future<SmartTurnOnnx> create(OrtSession session) async {
    if (session.inputNames.isEmpty || session.outputNames.isEmpty) {
      await session.close();
      throw const OnnxModelException('inputs');
    }
    // The input is read from `inputNames[0]` because the exported name differs between model builds.
    return SmartTurnOnnx._(session, session.inputNames.first, session.outputNames.first);
  }

  @override
  Future<double> probability(Float32List audio, {int sampleRate = SmartTurnInput.sampleRate}) async {
    final data = SmartTurnInput.prepare(audio, fromRate: sampleRate);
    final tensor = await OrtValue.fromList(data, [1, SmartTurnInput.windowSamples]);
    Map<String, OrtValue>? outputs;
    try {
      outputs = await _session.run({_input: tensor});
      final value = (await outputs[_output]!.asFlattenedList()).first as num;
      return value.toDouble();
    } finally {
      await tensor.dispose();
      if (outputs != null) {
        for (final v in outputs.values) {
          await v.dispose();
        }
      }
    }
  }

  @override
  Future<void> dispose() => _session.close();
}
