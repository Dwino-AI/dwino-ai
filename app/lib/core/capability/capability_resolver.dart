// Combines probes, self-tests and runtime failures into one state per feature. Pure Dart.
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';

class FeatureResolution {
  final Feature feature;
  final FeatureState state;
  const FeatureResolution(this.feature, this.state);

  /// The feature itself may be used only when it is verified.
  bool get usable => state == FeatureState.available;

  /// The implementation to use instead, or null when the feature itself is used. Always the documented fallback.
  Fallback? get fallback => usable ? null : feature.fallback;
}

abstract final class CapabilityResolver {
  /// Order of precedence: a failed probe, runtime demotion, a failed self-test, a passed self-test, then unverified.
  static Map<Feature, FeatureResolution> resolve(
    MatrixResult matrix,
    Map<Feature, SelfTestOutcome> outcomes,
    Set<Feature> demoted,
  ) {
    return {
      for (final feature in Feature.values)
        feature: FeatureResolution(feature, _state(feature, matrix, outcomes[feature], demoted.contains(feature))),
    };
  }

  static FeatureState _state(Feature feature, MatrixResult matrix, SelfTestOutcome? outcome, bool demoted) {
    if (matrix.states[feature] == FeatureState.unavailable) return FeatureState.unavailable;
    if (demoted) return FeatureState.demoted;
    // A probe that could not finish proves nothing either way: only a real failure of the operation (a failed
    // self-test) counts as failure.
    final unfinished = matrix.states[feature] == FeatureState.inconclusive;
    final unproven = unfinished ? FeatureState.inconclusive : FeatureState.unverified;
    if (outcome == null) return unproven;
    return switch (outcome.result) {
      SelfTestResult.passed => FeatureState.available,
      SelfTestResult.failed || SelfTestResult.error => FeatureState.unavailable,
      // A timeout or a skipped test proves nothing: stay unverified and use the fallback.
      SelfTestResult.timedOut || SelfTestResult.skipped => unproven,
    };
  }

  /// Features whose fallback is now selected and worth telling the user about (Requirement 32.13): a failed probe
  /// or self-test, or a runtime demotion. A feature that is merely unverified yet is not announced.
  static Set<Feature> announceable(Map<Feature, FeatureResolution> resolutions) => {
    for (final r in resolutions.values)
      if (r.feature.announcesFallback && (r.state == FeatureState.unavailable || r.state == FeatureState.demoted))
        r.feature,
  };
}

/// Counts consecutive runtime failures per feature; the third demotes it for the rest of the run
/// (Requirement 32.11).
class RuntimeDemotion {
  static const int threshold = 3;
  final Map<Feature, int> _failures = {};
  final Set<Feature> _demoted = {};

  Set<Feature> get demoted => Set.unmodifiable(_demoted);

  /// Returns true when this failure demotes the feature.
  bool reportFailure(Feature feature) {
    if (_demoted.contains(feature)) return false;
    final count = (_failures[feature] ?? 0) + 1;
    _failures[feature] = count;
    if (count >= threshold) {
      _demoted.add(feature);
      return true;
    }
    return false;
  }

  void reportSuccess(Feature feature) => _failures.remove(feature);
}
