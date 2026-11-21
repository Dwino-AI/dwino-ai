import 'dart:io' show Platform;

import 'package:dwino_ai/core/capability/capability_types.dart';

/// Native probes. The microphone API always exists; the permission is requested when a voice session starts.
Future<Map<Probe, bool>> platformSpecificProbes() async {
  final encoder = Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
  return {Probe.microphoneApi: true, Probe.nativeVideoEncoder: encoder};
}
