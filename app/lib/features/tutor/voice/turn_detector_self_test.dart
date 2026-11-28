import 'dart:typed_data';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/self_test_judges.dart';
import 'package:dwino_ai/core/capability/self_test_runner.dart';
import 'package:dwino_ai/features/tutor/voice/smart_turn.dart';

/// Self_Test of the Turn_Detector: output on a bundled sample must be finite and in [0, 1] (Requirement 32.8).
/// On failure the app ends turns on a silence timeout instead (Requirement 32.10).
class TurnDetectorSelfTest extends SelfTestCase {
  final Future<TurnDetector> Function() openModel;
  final Future<void> Function() closeModel;
  final Future<Float32List> Function() sample;
  TurnDetectorSelfTest({required this.openModel, required this.closeModel, required this.sample});

  /// The model is a Model_Pack file: the test runs once it is downloaded and verified.
  @override
  bool get needsModel => true;

  @override
  Feature get feature => Feature.turnDetector;

  /// Includes loading the model.
  @override
  Duration get timeout => const Duration(seconds: 30);

  @override
  Future<Verdict> run() async {
    final detector = await openModel();
    try {
      return SelfTestJudges.turnDetector(await detector.probability(await sample()));
    } finally {
      await closeModel();
    }
  }
}
