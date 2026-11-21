// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/credits/credit_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The public-beta implementation. It lives as long as the signed-in user, because its in-flight limiter and queued
/// reports belong to that user.

@ProviderFor(clientCreditService)
final clientCreditServiceProvider = ClientCreditServiceProvider._();

/// The public-beta implementation. It lives as long as the signed-in user, because its in-flight limiter and queued
/// reports belong to that user.

final class ClientCreditServiceProvider
    extends
        $FunctionalProvider<
          ClientCreditService,
          ClientCreditService,
          ClientCreditService
        >
    with $Provider<ClientCreditService> {
  /// The public-beta implementation. It lives as long as the signed-in user, because its in-flight limiter and queued
  /// reports belong to that user.
  ClientCreditServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'clientCreditServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$clientCreditServiceHash();

  @$internal
  @override
  $ProviderElement<ClientCreditService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ClientCreditService create(Ref ref) {
    return clientCreditService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ClientCreditService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ClientCreditService>(value),
    );
  }
}

String _$clientCreditServiceHash() =>
    r'3803f01d1e21064672cc7b0a3573c3f3df53bb3c';

/// The Phase S implementation (calls the privileged backend). It does not exist in the public beta.

@ProviderFor(serverCreditService)
final serverCreditServiceProvider = ServerCreditServiceProvider._();

/// The Phase S implementation (calls the privileged backend). It does not exist in the public beta.

final class ServerCreditServiceProvider
    extends $FunctionalProvider<CreditService, CreditService, CreditService>
    with $Provider<CreditService> {
  /// The Phase S implementation (calls the privileged backend). It does not exist in the public beta.
  ServerCreditServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serverCreditServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serverCreditServiceHash();

  @$internal
  @override
  $ProviderElement<CreditService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CreditService create(Ref ref) {
    return serverCreditService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreditService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreditService>(value),
    );
  }
}

String _$serverCreditServiceHash() =>
    r'dc06a4a3ee085b187ae1611ac8a9063ef6c3f619';

/// Feature code reads the credit service here and never knows which implementation it gets: the Feature_Flag
/// `serverCredits` selects it (Requirement 52.1).

@ProviderFor(creditService)
final creditServiceProvider = CreditServiceProvider._();

/// Feature code reads the credit service here and never knows which implementation it gets: the Feature_Flag
/// `serverCredits` selects it (Requirement 52.1).

final class CreditServiceProvider
    extends $FunctionalProvider<CreditService, CreditService, CreditService>
    with $Provider<CreditService> {
  /// Feature code reads the credit service here and never knows which implementation it gets: the Feature_Flag
  /// `serverCredits` selects it (Requirement 52.1).
  CreditServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'creditServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$creditServiceHash();

  @$internal
  @override
  $ProviderElement<CreditService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CreditService create(Ref ref) {
    return creditService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreditService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreditService>(value),
    );
  }
}

String _$creditServiceHash() => r'6babd286c9bb16e0fbdd68bee51826fa9d10ea14';
