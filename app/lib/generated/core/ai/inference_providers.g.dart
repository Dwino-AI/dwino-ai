// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/ai/inference_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The Inference_Preference of the signed-in user. Cloud only until a profile is read.

@ProviderFor(inferencePreference)
final inferencePreferenceProvider = InferencePreferenceProvider._();

/// The Inference_Preference of the signed-in user. Cloud only until a profile is read.

final class InferencePreferenceProvider
    extends
        $FunctionalProvider<
          InferencePreference,
          InferencePreference,
          InferencePreference
        >
    with $Provider<InferencePreference> {
  /// The Inference_Preference of the signed-in user. Cloud only until a profile is read.
  InferencePreferenceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inferencePreferenceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inferencePreferenceHash();

  @$internal
  @override
  $ProviderElement<InferencePreference> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  InferencePreference create(Ref ref) {
    return inferencePreference(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InferencePreference value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InferencePreference>(value),
    );
  }
}

String _$inferencePreferenceHash() =>
    r'11b9927223348af3945dda26b7cbb7f4b96e8ec5';

/// Runs the model calls that are not part of a Tutor turn through the hybrid SDK (Requirement 31, Property 35).

@ProviderFor(inferenceRouter)
final inferenceRouterProvider = InferenceRouterProvider._();

/// Runs the model calls that are not part of a Tutor turn through the hybrid SDK (Requirement 31, Property 35).

final class InferenceRouterProvider
    extends
        $FunctionalProvider<InferenceRouter, InferenceRouter, InferenceRouter>
    with $Provider<InferenceRouter> {
  /// Runs the model calls that are not part of a Tutor turn through the hybrid SDK (Requirement 31, Property 35).
  InferenceRouterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inferenceRouterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inferenceRouterHash();

  @$internal
  @override
  $ProviderElement<InferenceRouter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  InferenceRouter create(Ref ref) {
    return inferenceRouter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InferenceRouter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InferenceRouter>(value),
    );
  }
}

String _$inferenceRouterHash() => r'ad422da1ce60a23f46b651f05172e8eb0d3be96f';
