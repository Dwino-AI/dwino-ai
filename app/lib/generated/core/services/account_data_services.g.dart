// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/services/account_data_services.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(accountDeletionService)
final accountDeletionServiceProvider = AccountDeletionServiceProvider._();

final class AccountDeletionServiceProvider
    extends
        $FunctionalProvider<
          AccountDeletionService,
          AccountDeletionService,
          AccountDeletionService
        >
    with $Provider<AccountDeletionService> {
  AccountDeletionServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountDeletionServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountDeletionServiceHash();

  @$internal
  @override
  $ProviderElement<AccountDeletionService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountDeletionService create(Ref ref) {
    return accountDeletionService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountDeletionService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountDeletionService>(value),
    );
  }
}

String _$accountDeletionServiceHash() =>
    r'bb5c912e8577c86f085921e23b8471f7a99147df';

@ProviderFor(dataExportService)
final dataExportServiceProvider = DataExportServiceProvider._();

final class DataExportServiceProvider
    extends
        $FunctionalProvider<
          DataExportService,
          DataExportService,
          DataExportService
        >
    with $Provider<DataExportService> {
  DataExportServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dataExportServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dataExportServiceHash();

  @$internal
  @override
  $ProviderElement<DataExportService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DataExportService create(Ref ref) {
    return dataExportService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DataExportService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DataExportService>(value),
    );
  }
}

String _$dataExportServiceHash() => r'75fed825b5a31c6f1e92c50d91f9e8a6cfc6bb21';

@ProviderFor(archiveSharer)
final archiveSharerProvider = ArchiveSharerProvider._();

final class ArchiveSharerProvider
    extends $FunctionalProvider<ArchiveSharer, ArchiveSharer, ArchiveSharer>
    with $Provider<ArchiveSharer> {
  ArchiveSharerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'archiveSharerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$archiveSharerHash();

  @$internal
  @override
  $ProviderElement<ArchiveSharer> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ArchiveSharer create(Ref ref) {
    return archiveSharer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ArchiveSharer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ArchiveSharer>(value),
    );
  }
}

String _$archiveSharerHash() => r'c88c8c810dee82aab4562d86137d11e6ed8a5911';
