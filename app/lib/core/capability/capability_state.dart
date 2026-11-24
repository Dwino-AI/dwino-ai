import 'package:dwino_ai/core/capability/capability_resolver.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';

/// The visible result of a Retry: when it ended and the reason code (empty when the feature is fine).
class CheckReport {
  final DateTime at;
  final String reasonCode;
  const CheckReport(this.at, this.reasonCode);
}

/// Immutable snapshot of what the device can do.
class CapabilityState {
  final ProbeSnapshot? probes;
  final MatrixResult? matrix;
  final Map<Feature, SelfTestOutcome> outcomes;
  final Set<Feature> demoted;
  final Set<Feature> announced;

  /// Features whose probes have run (conclusively or not). Everything else is `unverified`: nothing is probed
  /// before the feature is about to be used.
  final Set<Feature> probed;

  /// Features whose check (probes, Self_Test, Retry) is running.
  final Set<Feature> checking;

  /// The last Retry result per feature.
  final Map<Feature, CheckReport> reports;

  const CapabilityState({
    this.probes,
    this.matrix,
    this.outcomes = const {},
    this.demoted = const {},
    this.announced = const {},
    this.probed = const {},
    this.checking = const {},
    this.reports = const {},
  });

  /// One resolution per feature. A feature that has not been probed yet is `unverified` (or `demoted`).
  Map<Feature, FeatureResolution> get resolutions {
    final m = matrix;
    final resolved = m == null
        ? const <Feature, FeatureResolution>{}
        : CapabilityResolver.resolve(m, outcomes, demoted);
    return {
      for (final f in Feature.values)
        f: probed.contains(f) && resolved[f] != null
            ? resolved[f]!
            : FeatureResolution(f, demoted.contains(f) ? FeatureState.demoted : FeatureState.unverified),
    };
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
    Set<Feature>? probed,
    Set<Feature>? checking,
    Map<Feature, CheckReport>? reports,
  }) => CapabilityState(
    probes: probes ?? this.probes,
    matrix: matrix ?? this.matrix,
    outcomes: outcomes ?? this.outcomes,
    demoted: demoted ?? this.demoted,
    announced: announced ?? this.announced,
    probed: probed ?? this.probed,
    checking: checking ?? this.checking,
    reports: reports ?? this.reports,
  );
}
