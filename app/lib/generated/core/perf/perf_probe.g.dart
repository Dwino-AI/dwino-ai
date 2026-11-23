// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/perf/perf_probe.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(perfProbe)
final perfProbeProvider = PerfProbeProvider._();

final class PerfProbeProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  PerfProbeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'perfProbeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$perfProbeHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return perfProbe(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$perfProbeHash() => r'3c05b176957a12cc4aa9a5475cac3e56395bb393';
