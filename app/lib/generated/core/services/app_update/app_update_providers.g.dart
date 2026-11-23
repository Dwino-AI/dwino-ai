// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/services/app_update/app_update_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The update notice to show, if any. The recommended-version check runs at start and on each return to the
/// foreground; on the web the deployed build is read at the same moments (Requirement 16.7, 16.9). Starts after the
/// first frame and never blocks a screen.

@ProviderFor(AppUpdate)
final appUpdateProvider = AppUpdateProvider._();

/// The update notice to show, if any. The recommended-version check runs at start and on each return to the
/// foreground; on the web the deployed build is read at the same moments (Requirement 16.7, 16.9). Starts after the
/// first frame and never blocks a screen.
final class AppUpdateProvider
    extends $NotifierProvider<AppUpdate, AppUpdateNotice> {
  /// The update notice to show, if any. The recommended-version check runs at start and on each return to the
  /// foreground; on the web the deployed build is read at the same moments (Requirement 16.7, 16.9). Starts after the
  /// first frame and never blocks a screen.
  AppUpdateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appUpdateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appUpdateHash();

  @$internal
  @override
  AppUpdate create() => AppUpdate();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppUpdateNotice value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppUpdateNotice>(value),
    );
  }
}

String _$appUpdateHash() => r'03030a7b472477944d8abecfbce6ff619bf23972';

/// The update notice to show, if any. The recommended-version check runs at start and on each return to the
/// foreground; on the web the deployed build is read at the same moments (Requirement 16.7, 16.9). Starts after the
/// first frame and never blocks a screen.

abstract class _$AppUpdate extends $Notifier<AppUpdateNotice> {
  AppUpdateNotice build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AppUpdateNotice, AppUpdateNotice>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AppUpdateNotice, AppUpdateNotice>,
              AppUpdateNotice,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
