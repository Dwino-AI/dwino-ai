import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

/// The bridge of platforms without an on-device model (other browsers, Windows, Linux): always `unsupported`, so the
/// router uses the cloud with no user action.
class UnsupportedHybridBridge implements HybridBridge {
  const UnsupportedHybridBridge();

  @override
  HybridStatus get status => const HybridUnsupported();

  @override
  Stream<HybridStatus> get statuses => const Stream.empty();

  @override
  HybridCapabilities get capabilities => HybridCapabilities.none;

  @override
  Future<HybridStatus> refresh() async => const HybridUnsupported();

  @override
  Future<HybridStatus> prepare() async => const HybridUnsupported();

  @override
  Future<String> generate(HybridRequest request, {HybridCancelToken? cancel}) =>
      Future.error(const HybridException(HybridFailure(kHybridNotReady)));

  @override
  Stream<String> generateStream(HybridRequest request, {HybridCancelToken? cancel}) =>
      Stream.error(const HybridException(HybridFailure(kHybridNotReady)));

  @override
  Future<void> dispose() async {}
}
