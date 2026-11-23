// What the Student can do about semantic search right now (Requirements 32.14, 33.10, 33.13). Pure Dart.
import 'package:dwino_ai/core/capability/capability_types.dart';

enum SemanticStatus {
  /// Keyword search only: the flag is off, no model is listed, or the probes or the Self_Test rejected the embedder.
  unavailable,

  /// Safari or a browser on iOS: no semantic search (the package returns zero vectors there). The native app is
  /// recommended.
  nativeAppRecommended,

  /// Possible, but the embedding model is not on the device. The search screen offers the download.
  modelMissing,
  downloading,

  /// The model is installed but the Student has not opted in (the toggle is off).
  optedOut,

  /// Installed and opted in, waiting for the embedder Self_Test.
  verifying,
  ready,
}

class SemanticStatusInputs {
  final bool webKit;
  final bool flagOn;
  final bool modelListed;
  final FeatureState featureState;
  final bool modelInstalled;
  final bool modelDownloading;
  final bool optedIn;

  const SemanticStatusInputs({
    required this.webKit,
    required this.flagOn,
    required this.modelListed,
    required this.featureState,
    required this.modelInstalled,
    required this.modelDownloading,
    required this.optedIn,
  });
}

SemanticStatus decideSemanticStatus(SemanticStatusInputs i) {
  if (i.webKit) return SemanticStatus.nativeAppRecommended;
  if (!i.flagOn || !i.modelListed) return SemanticStatus.unavailable;
  if (i.featureState == FeatureState.unavailable || i.featureState == FeatureState.demoted) {
    return SemanticStatus.unavailable;
  }
  if (!i.modelInstalled) return i.modelDownloading ? SemanticStatus.downloading : SemanticStatus.modelMissing;
  if (!i.optedIn) return SemanticStatus.optedOut;
  return i.featureState == FeatureState.available ? SemanticStatus.ready : SemanticStatus.verifying;
}
