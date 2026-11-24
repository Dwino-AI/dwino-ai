import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/model_feature_status.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticStatusInputs inputs({
  bool webKit = false,
  bool flagOn = true,
  bool modelListed = true,
  FeatureState featureState = FeatureState.unverified,
  bool modelInstalled = false,
  bool modelDownloading = false,
  bool optedIn = false,
  SupportVerdict support = SupportVerdict.supported,
}) => SemanticStatusInputs(
  webKit: webKit,
  support: support,
  flagOn: flagOn,
  modelListed: modelListed,
  featureState: featureState,
  modelInstalled: modelInstalled,
  modelDownloading: modelDownloading,
  optedIn: optedIn,
);

void main() {
  test('the model is offered when semantic search is possible and the model is missing', () {
    expect(decideSemanticStatus(inputs()), SemanticStatus.modelMissing);
    expect(decideSemanticStatus(inputs(modelDownloading: true)), SemanticStatus.downloading);
  });
  test('Safari and iOS browsers get the native app recommendation and never an offer', () {
    expect(decideSemanticStatus(inputs(webKit: true)), SemanticStatus.nativeAppRecommended);
    expect(
      decideSemanticStatus(
        inputs(webKit: true, modelInstalled: true, optedIn: true, featureState: FeatureState.available),
      ),
      SemanticStatus.nativeAppRecommended,
    );
  });
  test('no flag, no listed model, a failed probe or Self_Test, or a demoted feature means keyword search only', () {
    expect(decideSemanticStatus(inputs(flagOn: false)), SemanticStatus.unavailable);
    expect(decideSemanticStatus(inputs(modelListed: false)), SemanticStatus.unavailable);
    expect(
      decideSemanticStatus(inputs(support: const SupportVerdict.unsupported('no_hardware_webgpu'))),
      SemanticStatus.unavailable,
    );
    // A failed Self_Test counts only once the model is installed; a missing model is "needs download" first.
    expect(decideSemanticStatus(inputs(featureState: FeatureState.unavailable)), SemanticStatus.modelMissing);
    expect(
      decideSemanticStatus(inputs(featureState: FeatureState.unavailable, modelInstalled: true, optedIn: true)),
      SemanticStatus.unavailable,
    );
    expect(
      decideSemanticStatus(inputs(featureState: FeatureState.demoted, modelInstalled: true, optedIn: true)),
      SemanticStatus.unavailable,
    );
    expect(
      decideSemanticStatus(inputs(featureState: FeatureState.demoted, modelInstalled: true)),
      SemanticStatus.unavailable,
    );
  });
  test('pending probes show checking, an error or a timeout shows could-not-verify', () {
    expect(decideSemanticStatus(inputs(support: SupportVerdict.pending)), SemanticStatus.checking);
    expect(
      decideSemanticStatus(inputs(featureState: FeatureState.inconclusive, modelInstalled: true, optedIn: true)),
      SemanticStatus.couldNotVerify,
    );
  });
  test('an installed model needs the opt-in and a passed Self_Test', () {
    expect(decideSemanticStatus(inputs(modelInstalled: true)), SemanticStatus.optedOut);
    expect(decideSemanticStatus(inputs(modelInstalled: true, optedIn: true)), SemanticStatus.verifying);
    expect(
      decideSemanticStatus(inputs(modelInstalled: true, optedIn: true, featureState: FeatureState.available)),
      SemanticStatus.ready,
    );
  });
}
