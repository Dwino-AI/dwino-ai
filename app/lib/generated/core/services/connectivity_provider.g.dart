// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/services/connectivity_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the device has a network connection. It reports the link, not reachability of Firebase: a request can
/// still fail, and callers treat that as offline too.

@ProviderFor(online)
final onlineProvider = OnlineProvider._();

/// Whether the device has a network connection. It reports the link, not reachability of Firebase: a request can
/// still fail, and callers treat that as offline too.

final class OnlineProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the device has a network connection. It reports the link, not reachability of Firebase: a request can
  /// still fail, and callers treat that as offline too.
  OnlineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onlineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return online(ref);
  }
}

String _$onlineHash() => r'da56fad32777c4f11da2f5948643e51e9beccea2';
