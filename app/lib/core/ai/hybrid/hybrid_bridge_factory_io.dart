import 'dart:io' show Platform;

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';

/// Android, iOS and macOS have a native handler; every other native platform has no on-device model.
HybridBridge createPlatformHybridBridge() =>
    Platform.isAndroid || Platform.isIOS || Platform.isMacOS ? ChannelHybridBridge() : const UnsupportedHybridBridge();
