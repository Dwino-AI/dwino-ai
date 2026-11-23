import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/probes/platform_specific_probes_stub.dart'
    if (dart.library.io) 'package:dwino_ai/core/capability/probes/platform_specific_probes_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/capability/probes/platform_specific_probes_web.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mediapipe_audio/mediapipe_audio.dart'
    show queryAudioClassifierCapabilities, queryTextToSpeechCapabilities;
import 'package:mediapipe_retrieval/mediapipe_retrieval.dart'
    show BrowserEngine, TaskCapabilities, queryUniversalEmbedderCapabilities;

/// Runs every Capability_Probe once (Requirement 32.1). Takes well under 100 ms: the package queries read static
/// tables and the browser checks are capped. Never throws; a probe that fails reports false.
///
/// The hybrid probe is filled in by the Hybrid_Bridge (task 23) through [hybridAvailable].
Future<ProbeSnapshot> runPlatformProbes({bool hybridAvailable = false}) async {
  final specific = await platformSpecificProbes();
  final embedder = await _query(queryUniversalEmbedderCapabilities);
  final tts = await _query(queryTextToSpeechCapabilities);
  final classifier = await _query(queryAudioClassifierCapabilities);

  // The package describes the platform without parsing a user agent: OS, architecture and product version.
  final facts = embedder?.platform ?? tts?.platform ?? classifier?.platform;
  return ProbeSnapshot(
    platform: PlatformFacts(
      isWeb: kIsWeb,
      os: kIsWeb ? 'web' : (facts?.operatingSystem ?? 'unknown'),
      arch: facts?.architecture ?? 'unknown',
      osVersion: kIsWeb ? '' : (facts?.version ?? ''),
      webKit: kIsWeb && facts?.browserEngine == BrowserEngine.webkit,
    ),
    results: {
      ...specific,
      Probe.embedderSupported: embedder?.isSupported ?? false,
      Probe.textToSpeechSupported: tts?.isSupported ?? false,
      Probe.audioClassifierSupported: classifier?.isSupported ?? false,
      Probe.hybrid: hybridAvailable,
    },
  );
}

Future<TaskCapabilities?> _query(Future<TaskCapabilities> Function() query) async {
  try {
    return await query().timeout(const Duration(milliseconds: 80));
  } catch (_) {
    return null;
  }
}
