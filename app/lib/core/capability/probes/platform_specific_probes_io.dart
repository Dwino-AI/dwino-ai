import 'dart:io' show Platform;

import 'package:dwino_ai/core/capability/capability_types.dart';

/// Native probes: whether the platform has a streaming H.264 and Opus encoder.
Future<Map<Probe, ProbeResult>> platformSpecificProbes() async {
  final encoder = Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
  return {Probe.nativeVideoEncoder: encoder ? ProbeResult.available : const ProbeResult.unavailable('missing')};
}
