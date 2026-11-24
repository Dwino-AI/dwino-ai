// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/capability/user_agent_override.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Test seam for the browser gate. Always null in production. A test overrides it with a user agent string: the
/// browser check then behaves as on the web with that user agent, so it can run on the Dart VM where `kIsWeb` is
/// false. The web adapter of the browser check reads it before `navigator.userAgent`.

@ProviderFor(userAgentOverride)
final userAgentOverrideProvider = UserAgentOverrideProvider._();

/// Test seam for the browser gate. Always null in production. A test overrides it with a user agent string: the
/// browser check then behaves as on the web with that user agent, so it can run on the Dart VM where `kIsWeb` is
/// false. The web adapter of the browser check reads it before `navigator.userAgent`.

final class UserAgentOverrideProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// Test seam for the browser gate. Always null in production. A test overrides it with a user agent string: the
  /// browser check then behaves as on the web with that user agent, so it can run on the Dart VM where `kIsWeb` is
  /// false. The web adapter of the browser check reads it before `navigator.userAgent`.
  UserAgentOverrideProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'userAgentOverrideProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$userAgentOverrideHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return userAgentOverride(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$userAgentOverrideHash() => r'df883459c9c8f84c1694c9b77d597b8ba48be30a';
