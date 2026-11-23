import 'dart:io' show Platform;

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';

/// Android has the Kotlin handler, iOS and macOS the `firebase_ai_hybrid_apple` plugin; other native platforms have
/// no hybrid SDK.
HybridBridge createPlatformHybridBridge() {
  if (Platform.isAndroid) return ChannelHybridBridge();
  if (Platform.isIOS || Platform.isMacOS) return ChannelHybridBridge(capabilities: kAppleHybridCapabilities);
  return const UnsupportedHybridBridge();
}
