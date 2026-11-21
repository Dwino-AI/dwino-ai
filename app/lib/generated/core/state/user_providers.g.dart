// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/user_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The uid of the signed-in user, or null. Providers below rebuild (and drop their listeners) when it changes.

@ProviderFor(currentUid)
final currentUidProvider = CurrentUidProvider._();

/// The uid of the signed-in user, or null. Providers below rebuild (and drop their listeners) when it changes.

final class CurrentUidProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The uid of the signed-in user, or null. Providers below rebuild (and drop their listeners) when it changes.
  CurrentUidProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentUidProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentUidHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return currentUid(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$currentUidHash() => r'f1f37b772584573a85e4bc5ecd2dce8c09fcf4c1';

/// The User_Profile of the signed-in user, cache first. Null while signed out or before onboarding wrote it.

@ProviderFor(currentProfile)
final currentProfileProvider = CurrentProfileProvider._();

/// The User_Profile of the signed-in user, cache first. Null while signed out or before onboarding wrote it.

final class CurrentProfileProvider
    extends
        $FunctionalProvider<
          AsyncValue<Versioned<UserProfile>?>,
          Versioned<UserProfile>?,
          Stream<Versioned<UserProfile>?>
        >
    with
        $FutureModifier<Versioned<UserProfile>?>,
        $StreamProvider<Versioned<UserProfile>?> {
  /// The User_Profile of the signed-in user, cache first. Null while signed out or before onboarding wrote it.
  CurrentProfileProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentProfileProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentProfileHash();

  @$internal
  @override
  $StreamProviderElement<Versioned<UserProfile>?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Versioned<UserProfile>?> create(Ref ref) {
    return currentProfile(ref);
  }
}

String _$currentProfileHash() => r'50c2fc82a30aaee7f9a316fc0ca2952abda182f2';

/// Consent records of the signed-in user. Invalidate after adding one.

@ProviderFor(currentConsents)
final currentConsentsProvider = CurrentConsentsProvider._();

/// Consent records of the signed-in user. Invalidate after adding one.

final class CurrentConsentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ConsentRecord>>,
          List<ConsentRecord>,
          FutureOr<List<ConsentRecord>>
        >
    with
        $FutureModifier<List<ConsentRecord>>,
        $FutureProvider<List<ConsentRecord>> {
  /// Consent records of the signed-in user. Invalidate after adding one.
  CurrentConsentsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentConsentsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentConsentsHash();

  @$internal
  @override
  $FutureProviderElement<List<ConsentRecord>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ConsentRecord>> create(Ref ref) {
    return currentConsents(ref);
  }
}

String _$currentConsentsHash() => r'2de5dd8b25f9cbbc3c9e8226a225679801d9dcf4';
