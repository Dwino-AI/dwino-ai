import 'package:dwino_ai/core/data/models/enums.dart';

/// Where a model runs, as shown to the user (Requirement 31.13). Display only, never used to route a call.
enum ModelVariant {
  cloud,
  onDevice;

  bool get isOnDevice => this == onDevice;
}

/// The variant a hybrid call is expected to run on, before it runs (Requirement 31.13). The SDK decides in the end, so
/// this is display only: the on-device model when the Student prefers it and it is ready, the cloud otherwise.
ModelVariant expectedVariantOf({required bool prefersDevice, required bool deviceReady}) =>
    prefersDevice && deviceReady ? ModelVariant.onDevice : ModelVariant.cloud;

/// The variant that produced a result, read from the response (Requirement 31.13). Null when it is not known.
ModelVariant? producedVariant(ProducedBy producedBy) => switch (producedBy) {
  ProducedBy.onDevice => ModelVariant.onDevice,
  ProducedBy.cloud => ModelVariant.cloud,
  ProducedBy.unknown => null,
};
