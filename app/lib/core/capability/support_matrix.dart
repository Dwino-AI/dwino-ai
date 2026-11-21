// The Support_Matrix as a pure function (Requirement 32.2 to 32.7, 32.14). Pure Dart.
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// What the probe stage says before any self-test has run.
class MatrixResult {
  /// Required web capabilities that are missing. Non-empty means the unsupported-browser screen.
  final List<Probe> missingRequired;

  /// `unverified` or `unavailable` per self-tested feature (never `available`: that needs a passed self-test).
  final Map<Feature, FeatureState> states;

  const MatrixResult({required this.missingRequired, required this.states});

  bool get unsupportedBrowser => missingRequired.isNotEmpty;
}

abstract final class SupportMatrix {
  /// Capabilities without which the web app cannot run at all (Requirement 32.6).
  static const List<Probe> requiredOnWeb = [Probe.webAssembly, Probe.indexedDb, Probe.microphoneApi];

  static MatrixResult evaluate(ProbeSnapshot snapshot) {
    final p = snapshot.platform;
    final missing = p.isWeb ? [for (final probe in requiredOnWeb) if (!snapshot.has(probe)) probe] : <Probe>[];

    // On the web the recorder needs an AudioWorklet or MediaRecorder; native platforms always have a recorder.
    final canRecord = !p.isWeb || (snapshot.has(Probe.microphoneApi) && (snapshot.has(Probe.audioWorklet) || snapshot.has(Probe.mediaRecorder)));
    final onnx = !p.isWeb || snapshot.has(Probe.webAssembly);
    final voice = canRecord && onnx;

    final encoder = p.isWeb
        ? snapshot.has(Probe.webCodecsVideoH264) && snapshot.has(Probe.webCodecsAudioOpus)
        : snapshot.has(Probe.nativeVideoEncoder);

    FeatureState gate(bool supported) => supported ? FeatureState.unverified : FeatureState.unavailable;

    // Every self-tested feature stays `unverified` until its Self_Test passes. That also covers Safari and every iOS
    // browser (Requirement 32.14) without reading the user agent: nothing on the web is trusted before it passes.
    return MatrixResult(
      missingRequired: missing,
      states: {
        Feature.vad: gate(voice),
        Feature.turnDetector: gate(voice),
        Feature.localTts: gate(snapshot.has(Probe.textToSpeechSupported)),
        Feature.retrieval: gate(snapshot.has(Probe.embedderSupported)),
        Feature.videoEncoder: gate(encoder),
        Feature.hybrid: gate(snapshot.has(Probe.hybrid)),
      },
    );
  }

  /// Minimum versions to show on the unsupported-browser screen, from Remote_Config (Requirement 32.5), sorted by
  /// browser name. Versions are for display only: feature choice never reads them.
  static List<({String browser, String version})> minimumVersions(BrowserSupportConfig config) {
    final names = config.minVersions.keys.toList()..sort();
    return [for (final n in names) (browser: n, version: config.minVersions[n]!)];
  }
}
