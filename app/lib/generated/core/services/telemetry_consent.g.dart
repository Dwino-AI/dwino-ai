// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/services/telemetry_consent.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now.

@ProviderFor(TelemetryConsent)
final telemetryConsentProvider = TelemetryConsentProvider._();

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now.
final class TelemetryConsentProvider
    extends $NotifierProvider<TelemetryConsent, StoredConsent> {
  /// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
  /// network call) and reconfigures Analytics and Crashlytics now.
  TelemetryConsentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'telemetryConsentProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$telemetryConsentHash();

  @$internal
  @override
  TelemetryConsent create() => TelemetryConsent();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StoredConsent value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StoredConsent>(value),
    );
  }
}

String _$telemetryConsentHash() => r'73847f842668cc714bc84dab509fc24f252ab065';

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now.

abstract class _$TelemetryConsent extends $Notifier<StoredConsent> {
  StoredConsent build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StoredConsent, StoredConsent>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StoredConsent, StoredConsent>,
              StoredConsent,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
