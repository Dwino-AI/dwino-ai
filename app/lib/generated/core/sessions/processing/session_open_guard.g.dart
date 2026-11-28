// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/sessions/processing/session_open_guard.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(sessionOpenGuard)
final sessionOpenGuardProvider = SessionOpenGuardProvider._();

final class SessionOpenGuardProvider
    extends
        $FunctionalProvider<
          SessionOpenGuard,
          SessionOpenGuard,
          SessionOpenGuard
        >
    with $Provider<SessionOpenGuard> {
  SessionOpenGuardProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionOpenGuardProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionOpenGuardHash();

  @$internal
  @override
  $ProviderElement<SessionOpenGuard> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SessionOpenGuard create(Ref ref) {
    return sessionOpenGuard(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SessionOpenGuard value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SessionOpenGuard>(value),
    );
  }
}

String _$sessionOpenGuardHash() => r'e20de4424b6b8dc333560048c9ab352206c2ce7c';
