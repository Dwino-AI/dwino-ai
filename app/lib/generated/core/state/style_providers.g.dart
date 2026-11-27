// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/style_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The look of this device: standard or spooky. Like the theme it is a per-device preference, never written to
/// Firestore, and its key is not user-scoped, so it applies from the first frame and survives sign-out.

@ProviderFor(UiStyleChoice)
final uiStyleChoiceProvider = UiStyleChoiceProvider._();

/// The look of this device: standard or spooky. Like the theme it is a per-device preference, never written to
/// Firestore, and its key is not user-scoped, so it applies from the first frame and survives sign-out.
final class UiStyleChoiceProvider
    extends $NotifierProvider<UiStyleChoice, UiStyle> {
  /// The look of this device: standard or spooky. Like the theme it is a per-device preference, never written to
  /// Firestore, and its key is not user-scoped, so it applies from the first frame and survives sign-out.
  UiStyleChoiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'uiStyleChoiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$uiStyleChoiceHash();

  @$internal
  @override
  UiStyleChoice create() => UiStyleChoice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UiStyle value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UiStyle>(value),
    );
  }
}

String _$uiStyleChoiceHash() => r'61f6eee40c6a71792b0141e230f14daed47e8abe';

/// The look of this device: standard or spooky. Like the theme it is a per-device preference, never written to
/// Firestore, and its key is not user-scoped, so it applies from the first frame and survives sign-out.

abstract class _$UiStyleChoice extends $Notifier<UiStyle> {
  UiStyle build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<UiStyle, UiStyle>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<UiStyle, UiStyle>,
              UiStyle,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
