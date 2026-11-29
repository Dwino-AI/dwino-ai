import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';

HybridBridge createPlatformHybridBridge({required String backend, required String location}) => const UnsupportedHybridBridge();
