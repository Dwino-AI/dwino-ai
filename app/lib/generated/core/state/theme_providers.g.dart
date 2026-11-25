// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/theme_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The theme of this device. A per-device preference: it is never written to Firestore, and the key is not
/// user-scoped, so it survives sign-out and applies from the first frame, before sign-in.

@ProviderFor(ThemeChoice)
final themeChoiceProvider = ThemeChoiceProvider._();

/// The theme of this device. A per-device preference: it is never written to Firestore, and the key is not
/// user-scoped, so it survives sign-out and applies from the first frame, before sign-in.
final class ThemeChoiceProvider
    extends $NotifierProvider<ThemeChoice, ThemePreference> {
  /// The theme of this device. A per-device preference: it is never written to Firestore, and the key is not
  /// user-scoped, so it survives sign-out and applies from the first frame, before sign-in.
  ThemeChoiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'themeChoiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$themeChoiceHash();

  @$internal
  @override
  ThemeChoice create() => ThemeChoice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ThemePreference value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ThemePreference>(value),
    );
  }
}

String _$themeChoiceHash() => r'1995e2869469069d6658aaa6b6844a01ac56e4d2';

/// The theme of this device. A per-device preference: it is never written to Firestore, and the key is not
/// user-scoped, so it survives sign-out and applies from the first frame, before sign-in.

abstract class _$ThemeChoice extends $Notifier<ThemePreference> {
  ThemePreference build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ThemePreference, ThemePreference>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ThemePreference, ThemePreference>,
              ThemePreference,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
