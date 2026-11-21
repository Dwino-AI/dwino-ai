// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/auth/auth_snapshot.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(authSnapshot)
final authSnapshotProvider = AuthSnapshotProvider._();

final class AuthSnapshotProvider
    extends
        $FunctionalProvider<
          AsyncValue<AuthSnapshot>,
          AuthSnapshot,
          Stream<AuthSnapshot>
        >
    with $FutureModifier<AuthSnapshot>, $StreamProvider<AuthSnapshot> {
  AuthSnapshotProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authSnapshotProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authSnapshotHash();

  @$internal
  @override
  $StreamProviderElement<AuthSnapshot> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<AuthSnapshot> create(Ref ref) {
    return authSnapshot(ref);
  }
}

String _$authSnapshotHash() => r'98387c77cc81e38b15d8465fddd515b73b84e8ea';
