// The Support_Matrix as a pure function (Requirement 32.2 to 32.7, 32.14). Pure Dart.
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// What the probes say about each feature, before any self-test has run.
class MatrixResult {
  /// `unverified`, `inconclusive` or `unavailable` per self-tested feature (never `available`: that needs a passed
  /// self-test).
  final Map<Feature, FeatureState> states;

  const MatrixResult({required this.states});
}

abstract final class SupportMatrix {
  /// Whether the browser is supported is decided elsewhere, only from the browser name and version
  /// (`evaluateBrowser`). A probe result here only decides one feature.
  static MatrixResult evaluate(ProbeSnapshot snapshot) {
    final web = snapshot.platform.isWeb;

    // Every self-tested feature stays `unverified` until its Self_Test passes. That also covers Safari and every iOS
    // browser (Requirement 32.14) without reading the user agent: nothing on the web is trusted before it passes.
    FeatureState gate(Feature feature) {
      final results = [for (final probe in feature.probes(web: web)) snapshot.result(probe)];
      if (results.any((r) => r is ProbeUnavailable)) return FeatureState.unavailable;
      if (results.any((r) => r is ProbeInconclusive)) return FeatureState.inconclusive;
      return FeatureState.unverified;
    }

    return MatrixResult(states: {for (final feature in Feature.values) feature: gate(feature)});
  }

  /// Minimum versions to show on the unsupported-browser screen, from Remote_Config (Requirement 32.5), sorted by
  /// browser name. Versions are for display only: feature choice never reads them.
  static List<({String browser, String version})> minimumVersions(BrowserSupportConfig config) {
    final names = config.minVersions.keys.toList()..sort();
    return [for (final n in names) (browser: n, version: config.minVersions[n]!)];
  }
}
