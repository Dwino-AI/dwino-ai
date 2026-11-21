// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/ai/ai_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(modelEndpoint)
final modelEndpointProvider = ModelEndpointProvider._();

final class ModelEndpointProvider
    extends $FunctionalProvider<ModelEndpoint, ModelEndpoint, ModelEndpoint>
    with $Provider<ModelEndpoint> {
  ModelEndpointProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelEndpointProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelEndpointHash();

  @$internal
  @override
  $ProviderElement<ModelEndpoint> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ModelEndpoint create(Ref ref) {
    return modelEndpoint(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ModelEndpoint value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ModelEndpoint>(value),
    );
  }
}

String _$modelEndpointHash() => r'8ceb7b29110116ddf91b35d65aa85ddc29b80558';

/// One client per signed-in user, so failure counts and fallbacks never carry over to another account.

@ProviderFor(cloudClient)
final cloudClientProvider = CloudClientProvider._();

/// One client per signed-in user, so failure counts and fallbacks never carry over to another account.

final class CloudClientProvider
    extends $FunctionalProvider<CloudClient, CloudClient, CloudClient>
    with $Provider<CloudClient> {
  /// One client per signed-in user, so failure counts and fallbacks never carry over to another account.
  CloudClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cloudClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cloudClientHash();

  @$internal
  @override
  $ProviderElement<CloudClient> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CloudClient create(Ref ref) {
    return cloudClient(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CloudClient value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CloudClient>(value),
    );
  }
}

String _$cloudClientHash() => r'6e83ec2d15b084d9ea15f05ec0fb97e2f791e8f4';

@ProviderFor(aiGateway)
final aiGatewayProvider = AiGatewayProvider._();

final class AiGatewayProvider
    extends $FunctionalProvider<AiGateway, AiGateway, AiGateway>
    with $Provider<AiGateway> {
  AiGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'aiGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$aiGatewayHash();

  @$internal
  @override
  $ProviderElement<AiGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AiGateway create(Ref ref) {
    return aiGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AiGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AiGateway>(value),
    );
  }
}

String _$aiGatewayHash() => r'7ae1f322470927b612b4a6661085020fa93122c1';

/// Recovers credit markers once per signed-in user, at start (Requirement 52.7). Watched by the app root.

@ProviderFor(creditRecovery)
final creditRecoveryProvider = CreditRecoveryProvider._();

/// Recovers credit markers once per signed-in user, at start (Requirement 52.7). Watched by the app root.

final class CreditRecoveryProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Recovers credit markers once per signed-in user, at start (Requirement 52.7). Watched by the app root.
  CreditRecoveryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creditRecoveryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creditRecoveryHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return creditRecovery(ref);
  }
}

String _$creditRecoveryHash() => r'61f2ca9f200b0950f4170649ecc4b2a76e5ada25';
