import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

/// The bridge of platforms without the hybrid SDK: calls use the cloud client (Requirement 31.9).
class UnsupportedHybridBridge implements HybridBridge {
  const UnsupportedHybridBridge();

  @override
  bool get available => false;

  @override
  HybridStatus get status => const HybridUnsupported(kHybridNoSdk);

  @override
  Stream<HybridStatus> get statuses => const Stream.empty();

  @override
  HybridCapabilities get capabilities => HybridCapabilities.none;

  @override
  Future<HybridStatus> refresh() async => const HybridUnsupported(kHybridNoSdk);

  @override
  Future<HybridStatus> prepare() async => const HybridUnsupported(kHybridNoSdk);

  @override
  Future<HybridResponse> generate(HybridRequest request, {HybridCancelToken? cancel}) =>
      Future.error(const HybridException(HybridFailure(kHybridNotReady)));

  @override
  Stream<HybridChunk> generateStream(HybridRequest request, {HybridCancelToken? cancel}) =>
      Stream.error(const HybridException(HybridFailure(kHybridNotReady)));

  @override
  Future<void> dispose() async {}
}
