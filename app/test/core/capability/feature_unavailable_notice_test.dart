// Feature message with Retry (spec: startup-loading-and-browser-capability-rework, task 3.8).
import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/capability/feature_unavailable_notice.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

const _web = PlatformFacts(isWeb: true, os: 'web', arch: 'unknown');

void main() {
  testWidgets('shows the feature message and Retry runs the probes again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    final gate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        probeRunnerProvider.overrideWithValue(() async {
          calls++;
          await gate.future;
          return const ProbeSnapshot(
            platform: _web,
            results: {Probe.webCodecsVideoH264: true, Probe.webCodecsAudioOpus: true},
          );
        }),
        selfTestCasesProvider.overrideWithValue(const []),
        modelPackReadyProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: testApp(
          const FeatureUnavailableNotice(feature: Feature.videoEncoder, reason: FeatureState.inconclusive),
        ),
      ),
    );
    final t = AppLocale.en.translations.capability;
    expect(find.text(t.videoEncoderInconclusive), findsOneWidget);

    await tester.tap(find.text(t.retry));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(t.retry), findsNothing);
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(calls, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(container.read(capabilityControllerProvider).probed, contains(Feature.videoEncoder));
  });

  test('only unavailable, demoted and inconclusive states need a notice', () {
    for (final s in FeatureState.values) {
      expect(needsFeatureNotice(s), s != FeatureState.available && s != FeatureState.unverified);
    }
  });
}
