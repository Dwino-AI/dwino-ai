// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/search/index_sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The sync engine of the signed-in user, or null while signed out. The Memberships limit what may be indexed
/// (Property 40).

@ProviderFor(indexSyncEngine)
final indexSyncEngineProvider = IndexSyncEngineProvider._();

/// The sync engine of the signed-in user, or null while signed out. The Memberships limit what may be indexed
/// (Property 40).

final class IndexSyncEngineProvider
    extends
        $FunctionalProvider<
          AsyncValue<IndexSyncEngine?>,
          IndexSyncEngine?,
          FutureOr<IndexSyncEngine?>
        >
    with $FutureModifier<IndexSyncEngine?>, $FutureProvider<IndexSyncEngine?> {
  /// The sync engine of the signed-in user, or null while signed out. The Memberships limit what may be indexed
  /// (Property 40).
  IndexSyncEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'indexSyncEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$indexSyncEngineHash();

  @$internal
  @override
  $FutureProviderElement<IndexSyncEngine?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<IndexSyncEngine?> create(Ref ref) {
    return indexSyncEngine(ref);
  }
}

String _$indexSyncEngineHash() => r'2ab30ea48d62ec6a64fdab167eb8d501fd33310a';

/// Keeps the Retrieval_Index current for the app lifetime (Requirement 33). Everything starts after the first frame,
/// only for a user who finished onboarding, only in the foreground and while online:
/// - an incremental sync, then listeners on changes after the checkpoint, with retries and backoff;
/// - removal of the entries of a Workspace whose Membership ended;
/// - the vectors of existing chunks, filled in the background when the embedding model arrives or changes;
/// - the embedder Self_Test, run again when the embedding model finishes downloading;
/// - destruction of the index at sign-out and account deletion.

@ProviderFor(indexSyncStartup)
final indexSyncStartupProvider = IndexSyncStartupProvider._();

/// Keeps the Retrieval_Index current for the app lifetime (Requirement 33). Everything starts after the first frame,
/// only for a user who finished onboarding, only in the foreground and while online:
/// - an incremental sync, then listeners on changes after the checkpoint, with retries and backoff;
/// - removal of the entries of a Workspace whose Membership ended;
/// - the vectors of existing chunks, filled in the background when the embedding model arrives or changes;
/// - the embedder Self_Test, run again when the embedding model finishes downloading;
/// - destruction of the index at sign-out and account deletion.

final class IndexSyncStartupProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the Retrieval_Index current for the app lifetime (Requirement 33). Everything starts after the first frame,
  /// only for a user who finished onboarding, only in the foreground and while online:
  /// - an incremental sync, then listeners on changes after the checkpoint, with retries and backoff;
  /// - removal of the entries of a Workspace whose Membership ended;
  /// - the vectors of existing chunks, filled in the background when the embedding model arrives or changes;
  /// - the embedder Self_Test, run again when the embedding model finishes downloading;
  /// - destruction of the index at sign-out and account deletion.
  IndexSyncStartupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'indexSyncStartupProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$indexSyncStartupHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return indexSyncStartup(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$indexSyncStartupHash() => r'1059278e7ff9c73c1cd945ed5b027f60cb3be83d';
