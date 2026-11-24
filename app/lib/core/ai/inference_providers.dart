import 'package:dwino_ai/core/ai/ai_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/ai/inference_providers.g.dart';

/// The Inference_Preference of the signed-in user. Cloud only until a profile is read.
@Riverpod(keepAlive: true)
InferencePreference inferencePreference(Ref ref) =>
    ref.watch(currentProfileProvider).value?.valueOrNull?.inferencePreference ?? InferencePreference.cloudOnly;

/// Runs the model calls that are not part of a Tutor turn through the hybrid SDK (Requirement 31, Property 35).
@Riverpod(keepAlive: true)
InferenceRouter inferenceRouter(Ref ref) {
  final capability = ref.read(capabilityControllerProvider.notifier);
  return InferenceRouter(
    bridge: ref.watch(hybridBridgeProvider),
    generateHybrid: ref.watch(aiGatewayProvider).generateHybrid,
    generateCloud: ref.watch(aiGatewayProvider).generate,
    preference: () => ref.read(inferencePreferenceProvider),
    hybridFlag: () => ref.read(flagEnabledProvider(Flag.hybridInference)),
    selfTestFailed: () => switch (ref.read(capabilityControllerProvider).resolution(Feature.hybrid).state) {
      FeatureState.unavailable || FeatureState.demoted => true,
      _ => false,
    },
    ensureHybrid: () => capability.ensure(Feature.hybrid),
    onDeviceFailure: () => capability.reportFailure(Feature.hybrid),
    onDeviceSuccess: () => capability.reportSuccess(Feature.hybrid),
  );
}
