// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/services/telemetry_consent.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now, each from its own choice.

@ProviderFor(TelemetryConsent)
final telemetryConsentProvider = TelemetryConsentProvider._();

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now, each from its own choice.
final class TelemetryConsentProvider
    extends $NotifierProvider<TelemetryConsent, StoredConsent> {
  /// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
  /// network call) and reconfigures Analytics and Crashlytics now, each from its own choice.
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

String _$telemetryConsentHash() => r'db9740455d12657992d17b8002066282ab420a15';

/// Applies a new telemetry consent decision: stores it locally (so the next start configures collection before any
/// network call) and reconfigures Analytics and Crashlytics now, each from its own choice.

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

/// Re-applies collection when the `analytics` kill switch changes. Watched by the app root.

@ProviderFor(telemetrySync)
final telemetrySyncProvider = TelemetrySyncProvider._();

/// Re-applies collection when the `analytics` kill switch changes. Watched by the app root.

final class TelemetrySyncProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Re-applies collection when the `analytics` kill switch changes. Watched by the app root.
  TelemetrySyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'telemetrySyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$telemetrySyncHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return telemetrySync(ref);
  }
}

String _$telemetrySyncHash() => r'2018d671d5f318133199dfce70db10fda5f2db15';

@ProviderFor(analyticsService)
final analyticsServiceProvider = AnalyticsServiceProvider._();

final class AnalyticsServiceProvider
    extends
        $FunctionalProvider<
          AnalyticsService,
          AnalyticsService,
          AnalyticsService
        >
    with $Provider<AnalyticsService> {
  AnalyticsServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'analyticsServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$analyticsServiceHash();

  @$internal
  @override
  $ProviderElement<AnalyticsService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AnalyticsService create(Ref ref) {
    return analyticsService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnalyticsService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnalyticsService>(value),
    );
  }
}

String _$analyticsServiceHash() => r'bfc3c567b9bd82c356379eac42f2ccb15b9c1c4f';

@ProviderFor(crashService)
final crashServiceProvider = CrashServiceProvider._();

final class CrashServiceProvider
    extends $FunctionalProvider<CrashService, CrashService, CrashService>
    with $Provider<CrashService> {
  CrashServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'crashServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$crashServiceHash();

  @$internal
  @override
  $ProviderElement<CrashService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CrashService create(Ref ref) {
    return crashService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CrashService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CrashService>(value),
    );
  }
}

String _$crashServiceHash() => r'8b6258fbdf88ab7c9ef13f4249d621c7be63bcbe';
