// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/age/age_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The one clock every age decision reads (UTC). Tests override it.

@ProviderFor(ageClock)
final ageClockProvider = AgeClockProvider._();

/// The one clock every age decision reads (UTC). Tests override it.

final class AgeClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// The one clock every age decision reads (UTC). Tests override it.
  AgeClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ageClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ageClockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return ageClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$ageClockHash() => r'f9ff4b9f87962a076f78ecb9f3402bd50dde90bb';
