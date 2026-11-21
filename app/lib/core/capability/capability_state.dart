import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';

/// Immutable snapshot of what the device can do.
class CapabilityState {
  final ProbeSnapshot? probes;
  final MatrixResult? matrix;
  final Map<Feature, SelfTestOutcome> outcomes;
  final Set<Feature> demoted;
  final Set<Feature> announced;

  const CapabilityState({
    this.probes,
    this.matrix,
    this.outcomes = const {},
    this.demoted = const {},
    this.announced = const {},
  });

  /// True once the probe stage has run.
  bool get probed => matrix != null;

  bool get unsupportedBrowser => matrix?.unsupportedBrowser ?? false;

  /// One resolution per feature. Before the probes finish every feature is `unverified`.
  Map<Feature, FeatureResolution> get resolutions {
    final m = matrix;
    if (m == null) return {for (final f in Feature.values) f: FeatureResolution(f, FeatureState.unverified)};
    return CapabilityResolver.resolve(m, outcomes, demoted);
  }

  FeatureResolution resolution(Feature feature) => resolutions[feature]!;

  /// Features whose fallback should be announced and has not been yet.
  Set<Feature> get unannounced => CapabilityResolver.announceable(resolutions).difference(announced);

  CapabilityState copyWith({
    ProbeSnapshot? probes,
    MatrixResult? matrix,
    Map<Feature, SelfTestOutcome>? outcomes,
    Set<Feature>? demoted,
    Set<Feature>? announced,
  }) => CapabilityState(
    probes: probes ?? this.probes,
    matrix: matrix ?? this.matrix,
    outcomes: outcomes ?? this.outcomes,
    demoted: demoted ?? this.demoted,
    announced: announced ?? this.announced,
  );
}
