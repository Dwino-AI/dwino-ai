import 'dart:io' show Platform;

import 'package:dwino_ai/core/ai/hybrid/channel_hybrid_bridge.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/hybrid/unsupported_hybrid_bridge.dart';

/// Android has the native hybrid handler. Apple platforms wait for the decision on the Apple integration (design Open
/// Item 2) and use the cloud client until then; other native platforms have no hybrid SDK.
HybridBridge createPlatformHybridBridge() =>
    Platform.isAndroid ? ChannelHybridBridge() : const UnsupportedHybridBridge();
