// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../core/capability/browser/browser_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the browser reports, or null on native. The test seam [userAgentOverrideProvider] is read first.

@ProviderFor(browserInfo)
final browserInfoProvider = BrowserInfoProvider._();

/// What the browser reports, or null on native. The test seam [userAgentOverrideProvider] is read first.

final class BrowserInfoProvider
    extends $FunctionalProvider<BrowserInfo?, BrowserInfo?, BrowserInfo?>
    with $Provider<BrowserInfo?> {
  /// What the browser reports, or null on native. The test seam [userAgentOverrideProvider] is read first.
  BrowserInfoProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'browserInfoProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$browserInfoHash();

  @$internal
  @override
  $ProviderElement<BrowserInfo?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BrowserInfo? create(Ref ref) {
    return browserInfo(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BrowserInfo? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BrowserInfo?>(value),
    );
  }
}

String _$browserInfoHash() => r'4faa866717d44f31fb0356b1058b118789448386';

/// The browser gate result. Decided only by browser name and version and the effective `cfg_browser_support`
/// section, never by a Capability_Probe. Native builds are always supported.

@ProviderFor(browserVerdict)
final browserVerdictProvider = BrowserVerdictProvider._();

/// The browser gate result. Decided only by browser name and version and the effective `cfg_browser_support`
/// section, never by a Capability_Probe. Native builds are always supported.

final class BrowserVerdictProvider
    extends $FunctionalProvider<BrowserVerdict, BrowserVerdict, BrowserVerdict>
    with $Provider<BrowserVerdict> {
  /// The browser gate result. Decided only by browser name and version and the effective `cfg_browser_support`
  /// section, never by a Capability_Probe. Native builds are always supported.
  BrowserVerdictProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'browserVerdictProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$browserVerdictHash();

  @$internal
  @override
  $ProviderElement<BrowserVerdict> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BrowserVerdict create(Ref ref) {
    return browserVerdict(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BrowserVerdict value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BrowserVerdict>(value),
    );
  }
}

String _$browserVerdictHash() => r'a3a45787dd8863e55272c48d1534ac8baac1a549';
