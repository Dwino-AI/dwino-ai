// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/ai/hybrid/hybrid_startup.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reads the on-device model status once the probes ran, and keeps the hybrid probe and its Self_Test current. It
/// never downloads or initialises a model: only an explicit user action does (Requirement 40.7, design Hybrid_Bridge).

@ProviderFor(hybridStartup)
final hybridStartupProvider = HybridStartupProvider._();

/// Reads the on-device model status once the probes ran, and keeps the hybrid probe and its Self_Test current. It
/// never downloads or initialises a model: only an explicit user action does (Requirement 40.7, design Hybrid_Bridge).

final class HybridStartupProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Reads the on-device model status once the probes ran, and keeps the hybrid probe and its Self_Test current. It
  /// never downloads or initialises a model: only an explicit user action does (Requirement 40.7, design Hybrid_Bridge).
  HybridStartupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hybridStartupProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hybridStartupHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return hybridStartup(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hybridStartupHash() => r'8f38172e9d8a58e61145a2c3704431a0fb195f4e';
