// Property 8 (spec: onboarding-age-and-on-device-model-fixes, task 3.4): the status follows the fixed order.
// **Validates: Requirements 2.7, 2.8, 2.11, 2.13, 2.14**
import 'package:dwino_ai/core/capability/model_feature_status.dart';
import 'package:flutter_test/flutter_test.dart';

const _supports = <SupportVerdict>[
  SupportVerdict.pending,
  SupportVerdict.supported,
  SupportVerdict.unsupported('no_hardware_webgpu'),
  SupportVerdict.inconclusive('timeout'),
];
const _installs = <InstallVerdict>[
  InstallVerdict.unknown,
  InstallVerdict.missing,
  InstallVerdict.downloading(0.5),
  InstallVerdict.verifying(0.5),
  InstallVerdict.installed,
  InstallVerdict.downloadFailed('network'),
];
const _checks = <CheckVerdict>[
  CheckVerdict.none,
  CheckVerdict.running,
  CheckVerdict.passed,
  CheckVerdict.failed('quality_failed'),
  CheckVerdict.error('open_failed'),
  CheckVerdict.timedOut,
];

void main() {
  test('every combination follows the order support, install, check', () {
    for (final s in _supports) {
      for (final i in _installs) {
        for (final c in _checks) {
          final status = decideModelFeatureStatus(s, i, c);
          final reason = '$s $i $c -> $status';
          if (s is SupportPending) {
            expect(status.stage, ModelFeatureStage.checking, reason: reason);
          } else if (s is SupportUnsupported) {
            expect(status.stage, ModelFeatureStage.notSupported, reason: reason);
            expect(status.reason, 'no_hardware_webgpu', reason: reason);
          } else if (i is! InstallInstalled) {
            expect(
              status.stage,
              anyOf(ModelFeatureStage.needsDownload, ModelFeatureStage.downloading, ModelFeatureStage.verifyingFile),
              reason: reason,
            );
          } else {
            final expected = switch (c) {
              CheckNone() || CheckRunning() => ModelFeatureStage.verifyingModel,
              CheckPassed() => ModelFeatureStage.ready,
              CheckFailed() => ModelFeatureStage.failed,
              CheckError() || CheckTimedOut() => ModelFeatureStage.couldNotVerify,
            };
            expect(status.stage, expected, reason: reason);
          }
          // An error or a timeout is never "not supported" or "failed".
          if (c is CheckError || c is CheckTimedOut) {
            expect(status.stage, isNot(ModelFeatureStage.failed), reason: reason);
            if (s is! SupportUnsupported) expect(status.stage, isNot(ModelFeatureStage.notSupported), reason: reason);
          }
        }
      }
    }
  });

  test('error and timeout carry their reason code', () {
    expect(
      decideModelFeatureStatus(
        SupportVerdict.supported,
        InstallVerdict.installed,
        const CheckVerdict.error('open_failed'),
      ),
      const ModelFeatureStatus(ModelFeatureStage.couldNotVerify, reason: 'open_failed'),
    );
    expect(
      decideModelFeatureStatus(SupportVerdict.supported, InstallVerdict.installed, CheckVerdict.timedOut).reason,
      'timeout',
    );
  });
}
