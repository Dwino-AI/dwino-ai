// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/spider_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the spider companion of the spooky look is on. A per-device preference: the key is not user-scoped, the
/// value is never written to the profile, and it is on when nothing usable is stored.

@ProviderFor(SpiderPreference)
final spiderPreferenceProvider = SpiderPreferenceProvider._();

/// Whether the spider companion of the spooky look is on. A per-device preference: the key is not user-scoped, the
/// value is never written to the profile, and it is on when nothing usable is stored.
final class SpiderPreferenceProvider
    extends $NotifierProvider<SpiderPreference, bool> {
  /// Whether the spider companion of the spooky look is on. A per-device preference: the key is not user-scoped, the
  /// value is never written to the profile, and it is on when nothing usable is stored.
  SpiderPreferenceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'spiderPreferenceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$spiderPreferenceHash();

  @$internal
  @override
  SpiderPreference create() => SpiderPreference();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$spiderPreferenceHash() => r'55f92d391f32f9bde966f67a967f4766a8be11b1';

/// Whether the spider companion of the spooky look is on. A per-device preference: the key is not user-scoped, the
/// value is never written to the profile, and it is on when nothing usable is stored.

abstract class _$SpiderPreference extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
