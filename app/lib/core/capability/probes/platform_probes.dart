import 'dart:async' show TimeoutException;

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/probes/platform_specific_probes_stub.dart'
    if (dart.library.io) 'package:dwino_ai/core/capability/probes/platform_specific_probes_io.dart'
    if (dart.library.js_interop) 'package:dwino_ai/core/capability/probes/platform_specific_probes_web.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mediapipe_audio/mediapipe_audio.dart'
    show queryAudioClassifierCapabilities, queryTextToSpeechCapabilities;
import 'package:mediapipe_retrieval/mediapipe_retrieval.dart'
    show BrowserEngine, TaskCapabilities, queryUniversalEmbedderCapabilities;

/// Runs the Capability_Probes. Called only when a feature is about to be used (`CapabilityController.ensure`), never
/// at start-up. Never throws; a probe that fails reports false, and a package query that does not finish within its
/// generous timeout is `inconclusive`, never missing (Requirement 2.13).
///
/// The hybrid probe is filled in by the Hybrid_Bridge (task 23) through [hybridAvailable].
Future<ProbeSnapshot> runPlatformProbes({bool hybridAvailable = false}) async {
  final specific = await platformSpecificProbes();
  final unfinished = <Probe>{
    for (final entry in specific.entries)
      if (entry.value is ProbeInconclusive) entry.key,
  };
  final embedder = await _query(queryUniversalEmbedderCapabilities, () => unfinished.add(Probe.embedderSupported));
  final tts = await _query(queryTextToSpeechCapabilities, () => unfinished.add(Probe.textToSpeechSupported));
  final classifier = await _query(
    queryAudioClassifierCapabilities,
    () => unfinished.add(Probe.audioClassifierSupported),
  );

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
      for (final entry in specific.entries) entry.key: entry.value is ProbeAvailable,
      Probe.embedderSupported: embedder?.isSupported ?? false,
      Probe.textToSpeechSupported: tts?.isSupported ?? false,
      Probe.audioClassifierSupported: classifier?.isSupported ?? false,
      Probe.hybrid: hybridAvailable,
    },
    inconclusive: unfinished,
  );
}

/// A query that does not finish in [_queryTimeout] reports through [onTimeout] and returns null.
Future<TaskCapabilities?> _query(Future<TaskCapabilities> Function() query, void Function() onTimeout) async {
  try {
    return await query().timeout(_queryTimeout);
  } on TimeoutException {
    onTimeout();
    return null;
  } catch (_) {
    return null;
  }
}

const _queryTimeout = Duration(seconds: 10);
