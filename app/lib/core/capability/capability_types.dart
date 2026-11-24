// Capability model (Requirement 32, design "Capability service and self-tests"). Pure Dart.
//
// Features are chosen from probe results, never from the browser name or user agent.

/// One runtime feature test. Each reports true when the capability is present.
enum Probe {
  webGpu,
  webCodecsVideoH264,
  webCodecsAudioOpus,

  /// The device or browser can run the native or web hybrid bridge (task 23 supplies the answer).
  hybrid,

  /// Native platforms only: the platform has a streaming H.264 and Opus encoder.
  nativeVideoEncoder,

  /// The `mediapipe_retrieval` capability query accepts this platform (OS, architecture, WebGPU, engine).
  embedderSupported,

  /// The `mediapipe_audio` text-to-speech capability query accepts this platform.
  textToSpeechSupported,

  /// The `mediapipe_audio` audio classifier capability query accepts this platform.
  audioClassifierSupported,
}

/// A feature with a probe stage and a self-test stage.
enum Feature {
  vad('vad'),
  turnDetector('turn_detector'),
  localTts('local_tts'),
  retrieval('retrieval'),
  videoEncoder('video_encoder'),
  hybrid('hybrid');

  /// The code sent in analytics events.
  final String code;
  const Feature(this.code);
}

/// `available`: probe and self-test passed (or no self-test exists). `unverified`: probes pass (or none ran yet), the
/// self-test has not passed yet. `unavailable`: a probe or the self-test failed. `demoted`: failed 3 times at runtime.
/// `inconclusive`: a probe could not finish (for example a timeout). It is not a failure: the real operation may be
/// tried, and only a real failure of that operation counts (Requirement 2.14).
enum FeatureState { available, unverified, unavailable, demoted, inconclusive }

/// The outcome of one probe. A probe that cannot finish is `inconclusive`, never `unavailable` (Requirement 2.13).
sealed class ProbeResult {
  const ProbeResult();
  static const ProbeResult available = ProbeAvailable();
  const factory ProbeResult.unavailable(String reason) = ProbeUnavailable;
  const factory ProbeResult.inconclusive(String reason) = ProbeInconclusive;
}

final class ProbeAvailable extends ProbeResult {
  const ProbeAvailable();
}

final class ProbeUnavailable extends ProbeResult {
  final String reason;
  const ProbeUnavailable(this.reason);
}

final class ProbeInconclusive extends ProbeResult {
  final String reason;
  const ProbeInconclusive(this.reason);
}

/// What replaces a feature that is not usable (Requirement 32.10).
enum Fallback {
  /// Voice features show the setup or unsupported message.
  voiceUnavailable,

  /// End the turn after a silence timeout.
  silenceTimeout,
  cloudTts,
  lexicalIndex,

  /// No turns are sent: tutor sessions are video based, so the session says they are not supported here.
  sessionsUnsupported,
  cloudRoute,
}

extension FeatureProbes on Feature {
  /// The probes that decide this feature, run by `CapabilityController.ensure` when the feature is about to be used.
  /// Features without a probe (VAD, Turn_Detector) have only their Self_Test.
  List<Probe> probes({required bool web}) => switch (this) {
    Feature.vad || Feature.turnDetector => const [],
    Feature.localTts => const [Probe.textToSpeechSupported],
    Feature.retrieval => web ? const [Probe.webGpu, Probe.embedderSupported] : const [Probe.embedderSupported],
    Feature.videoEncoder =>
      web ? const [Probe.webCodecsVideoH264, Probe.webCodecsAudioOpus] : const [Probe.nativeVideoEncoder],
    Feature.hybrid => const [Probe.hybrid],
  };
}

extension FeatureFallback on Feature {
  Fallback get fallback => switch (this) {
    Feature.vad => Fallback.voiceUnavailable,
    Feature.turnDetector => Fallback.silenceTimeout,
    Feature.localTts => Fallback.cloudTts,
    Feature.retrieval => Fallback.lexicalIndex,
    Feature.videoEncoder => Fallback.sessionsUnsupported,
    Feature.hybrid => Fallback.cloudRoute,
  };

  /// Features whose fallback changes what the user experiences or pays, so a selected fallback is announced once
  /// per run (Requirement 32.13). Retrieval and hybrid are opt-in, so they stay silent.
  bool get announcesFallback => switch (this) {
    Feature.vad || Feature.turnDetector || Feature.localTts || Feature.videoEncoder => true,
    Feature.retrieval || Feature.hybrid => false,
  };
}

/// Operating system and architecture facts, for the Support_Matrix and for diagnostics.
class PlatformFacts {
  final bool isWeb;

  /// `android`, `ios`, `macos`, `web`, or another Dart operating system name.
  final String os;

  /// `arm64`, `x64`, `arm` or `unknown`.
  final String arch;

  /// Product version such as `14.2`, or empty when unknown. On the web this is empty (no user agent parsing).
  final String osVersion;

  /// The browser runs on WebKit (Safari and every browser on iOS), as the retrieval package reports it from its own
  /// capability query. Only used to recommend the native app (Requirement 32.14); features still come from probes.
  final bool webKit;
  const PlatformFacts({
    required this.isWeb,
    required this.os,
    required this.arch,
    this.osVersion = '',
    this.webKit = false,
  });

  bool get isNativeMobileOrDesktop => !isWeb && (os == 'android' || os == 'ios' || os == 'macos');

  /// Part of the cache key of self-test results: they are valid for one OS version.
  String get cacheToken => '$os/$arch/$osVersion';
}

/// The outcome of the probe stage.
class ProbeSnapshot {
  final PlatformFacts platform;
  final Map<Probe, bool> results;

  /// Probes that could not finish. They are neither present nor missing.
  final Set<Probe> inconclusive;
  const ProbeSnapshot({required this.platform, required this.results, this.inconclusive = const {}});

  bool has(Probe probe) => !inconclusive.contains(probe) && (results[probe] ?? false);

  ProbeResult result(Probe probe) {
    if (inconclusive.contains(probe)) return const ProbeResult.inconclusive('unfinished');
    return (results[probe] ?? false) ? ProbeResult.available : const ProbeResult.unavailable('missing');
  }
}

/// Outcome of one self-test.
enum SelfTestResult { passed, failed, error, timedOut, skipped }

class SelfTestOutcome {
  final SelfTestResult result;
  final DateTime at;

  /// A short code for diagnostics (never content).
  final String code;
  const SelfTestOutcome(this.result, this.at, {this.code = ''});

  bool get passed => result == SelfTestResult.passed;
}
