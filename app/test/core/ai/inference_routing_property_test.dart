import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// The rule of Property 35, written independently of [selectInferencePlan].
InferencePlan _expected({
  required InferenceTask task,
  required bool available,
  required InferencePreference preference,
  required bool flag,
  required bool selfTestFailed,
  required bool checkPassed,
  required HybridStatus status,
}) {
  const tutor = {InferenceTask.tutorTurn, InferenceTask.transcription, InferenceTask.cloudSpeech};
  if (tutor.contains(task) || !available) return const CloudClientPlan();
  final device = preference == InferencePreference.onDeviceWithCloudFallback && flag && !selfTestFailed;
  if (!device) return checkPassed ? const BridgePlan(HybridMode.onlyInCloud) : const RefusePlan();
  if (checkPassed) return const BridgePlan(HybridMode.preferOnDevice);
  if (status is HybridReady) return const BridgePlan(HybridMode.onlyOnDevice);
  return const RefusePlan();
}

void main() {
  final statuses = <HybridStatus>[
    const HybridUnsupported(),
    const HybridDownloadable(),
    const HybridDownloading(0.3),
    const HybridReady(),
    const HybridFailed(HybridFailure('x')),
  ];

  // Feature: dwino-ai-platform, Property 35: Inference routing
  property('Feature: dwino-ai-platform, Property 35: Inference routing', () {
    forAll(
      combine4(
        combine2(constantFrom(InferenceTask.values), constantFrom(InferencePreference.values)),
        constantFrom(statuses),
        combine4(boolean(), boolean(), boolean(), boolean()),
        boolean(),
      ),
      (v) {
        final ((task, preference), status, (available, flag, selfTestFailed, checkPassed), _) = v;
        final plan = selectInferencePlan(
          task: task,
          bridgeAvailable: available,
          preference: preference,
          hybridFlag: flag,
          selfTestFailed: selfTestFailed,
          checkPassed: checkPassed,
          status: status,
        );
        expect(
          plan,
          _expected(
            task: task,
            available: available,
            preference: preference,
            flag: flag,
            selfTestFailed: selfTestFailed,
            checkPassed: checkPassed,
            status: status,
          ),
        );
        // The calls of a Tutor turn never use the bridge.
        if (task.partOfTutorTurn) expect(plan, const CloudClientPlan());
        // A call that may reach the cloud only runs after a passed check.
        if (plan case BridgePlan(:final mode) when mode != HybridMode.onlyOnDevice) expect(checkPassed, isTrue);
      },
    );
  });
}
