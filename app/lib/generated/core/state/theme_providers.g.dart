// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/theme_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Light, dark or system (Requirement 37.2). The User_Profile holds the choice. A copy on the device applies it
/// from the first frame, before the profile loads, and on the screens before sign-in.

@ProviderFor(ThemeChoice)
final themeChoiceProvider = ThemeChoiceProvider._();

/// Light, dark or system (Requirement 37.2). The User_Profile holds the choice. A copy on the device applies it
/// from the first frame, before the profile loads, and on the screens before sign-in.
final class ThemeChoiceProvider
    extends $NotifierProvider<ThemeChoice, ThemePreference> {
  /// Light, dark or system (Requirement 37.2). The User_Profile holds the choice. A copy on the device applies it
  /// from the first frame, before the profile loads, and on the screens before sign-in.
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

String _$themeChoiceHash() => r'26f5d8c0c51dd8d7a2d5d2d299ee9ecb9219d37e';

/// Light, dark or system (Requirement 37.2). The User_Profile holds the choice. A copy on the device applies it
/// from the first frame, before the profile loads, and on the screens before sign-in.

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
