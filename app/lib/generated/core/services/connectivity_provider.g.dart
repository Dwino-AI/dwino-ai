// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/services/connectivity_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The platform's network link combined with the Firestore snapshot metadata of the signed-in user (Requirement
/// 34): whether the server is reachable and whether writes are waiting.

@ProviderFor(connectivityState)
final connectivityStateProvider = ConnectivityStateProvider._();

/// The platform's network link combined with the Firestore snapshot metadata of the signed-in user (Requirement
/// 34): whether the server is reachable and whether writes are waiting.

final class ConnectivityStateProvider
    extends
        $FunctionalProvider<
          AsyncValue<ConnectivityState>,
          ConnectivityState,
          Stream<ConnectivityState>
        >
    with
        $FutureModifier<ConnectivityState>,
        $StreamProvider<ConnectivityState> {
  /// The platform's network link combined with the Firestore snapshot metadata of the signed-in user (Requirement
  /// 34): whether the server is reachable and whether writes are waiting.
  ConnectivityStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'connectivityStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$connectivityStateHash();

  @$internal
  @override
  $StreamProviderElement<ConnectivityState> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<ConnectivityState> create(Ref ref) {
    return connectivityState(ref);
  }
}

String _$connectivityStateHash() => r'99392e3dee2c0904ba40a7cda4d2a0684214dbc0';

/// Whether cloud actions may run: the link is up and Firestore still reaches the server. Offline, cloud calls,
/// settlement and search sync are disabled and the screens show the offline banner (Requirement 34.3).

@ProviderFor(online)
final onlineProvider = OnlineProvider._();

/// Whether cloud actions may run: the link is up and Firestore still reaches the server. Offline, cloud calls,
/// settlement and search sync are disabled and the screens show the offline banner (Requirement 34.3).

final class OnlineProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether cloud actions may run: the link is up and Firestore still reaches the server. Offline, cloud calls,
  /// settlement and search sync are disabled and the screens show the offline banner (Requirement 34.3).
  OnlineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onlineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return online(ref);
  }
}

String _$onlineHash() => r'befe1efb78892a2e5e1b378e09fba0f1643930c8';

/// Writes are queued and not acknowledged by the server yet.

@ProviderFor(hasPendingWrites)
final hasPendingWritesProvider = HasPendingWritesProvider._();

/// Writes are queued and not acknowledged by the server yet.

final class HasPendingWritesProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Writes are queued and not acknowledged by the server yet.
  HasPendingWritesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hasPendingWritesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hasPendingWritesHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return hasPendingWrites(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$hasPendingWritesHash() => r'5f24858e3c17b75b0ec9fd136386534ecfeda9b1';
