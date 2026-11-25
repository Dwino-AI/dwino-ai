import 'dart:typed_data';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_providers.dart';
import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/settings/inference_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_hybrid_bridge.dart';
import '../../helpers/pump_app.dart';

class _Profiles implements ProfileRepository {
  final updates = <InferencePreference>[];
  @override
  Future<void> update(
    String uid, {
    String? displayName,
    Uint8List? avatar,
    int? birthYear,
    int? birthMonth,
    String? locale,
    InferencePreference? inferencePreference,
    ThemePreference? themePreference,
    bool? onboardingComplete,
    String? lastActiveWorkspaceId,
  }) async {
    if (inferencePreference != null) updates.add(inferencePreference);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Caps extends CapabilityController {
  final ensured = <Feature>[];
  @override
  Future<void> ensure(Feature feature) async => ensured.add(feature);
}

void main() {
  setUpAll(loadAppFonts);

  late _Caps caps;
  Future<_Profiles> pump(
    WidgetTester tester, {
    required InferencePreference pref,
    required FakeHybridBridge bridge,
  }) async {
    final profiles = _Profiles();
    caps = _Caps();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('u1'),
          profileRepositoryProvider.overrideWithValue(profiles),
          inferencePreferenceProvider.overrideWithValue(pref),
          capabilityControllerProvider.overrideWith(() => caps),
          hybridBridgeProvider.overrideWithValue(bridge),
          hybridStatusProvider.overrideWith((ref) => Stream.value(bridge.status)),
        ],
        child: testApp(const SingleChildScrollView(child: InferenceSettings())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    return profiles;
  }

  testWidgets('both choices are described; the on-device one says the models are less powerful', (tester) async {
    final profiles = await pump(tester, pref: InferencePreference.cloudOnly, bridge: FakeHybridBridge());
    expect(find.text('Cloud only'), findsOneWidget);
    expect(find.textContaining('less powerful'), findsOneWidget);
    // The model card shows only with the on-device choice.
    expect(find.text('On-device language model'), findsNothing);
    await tester.tap(find.text('On this device first'));
    await tester.pump();
    expect(profiles.updates, [InferencePreference.onDeviceWithCloudFallback]);
  });

  testWidgets('a downloadable model offers a download that calls prepare', (tester) async {
    final bridge = FakeHybridBridge(status: const HybridDownloadable());
    await pump(tester, pref: InferencePreference.onDeviceWithCloudFallback, bridge: bridge);
    expect(find.textContaining("isn't on this device yet"), findsOneWidget);
    await tester.tap(find.text('Download'));
    await tester.pump();
    expect(bridge.prepareCalls, 1);
    expect(caps.ensured, [Feature.hybrid]);
  });

  testWidgets('Apple Intelligence off asks the user to turn it on, with no download', (tester) async {
    final bridge = FakeHybridBridge(
      status: const HybridFailed(HybridFailure(kHybridAppleIntelligenceOff, retryable: true)),
    );
    await pump(tester, pref: InferencePreference.onDeviceWithCloudFallback, bridge: bridge);
    expect(find.textContaining('Turn on Apple Intelligence'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
  });

  testWidgets('a ready model says so; a platform without the SDK says the cloud is used', (tester) async {
    await pump(tester, pref: InferencePreference.onDeviceWithCloudFallback, bridge: FakeHybridBridge());
    expect(find.text('The on-device model is ready.'), findsOneWidget);
    await pump(tester, pref: InferencePreference.onDeviceWithCloudFallback, bridge: FakeHybridBridge(available: false));
    expect(find.textContaining('so the cloud is used'), findsOneWidget);
  });

  testWidgets('unknown shows checking and the separate-model wording', (tester) async {
    await pump(
      tester,
      pref: InferencePreference.onDeviceWithCloudFallback,
      bridge: FakeHybridBridge(status: const HybridUnknown()),
    );
    expect(find.text('Checking the on-device language model…'), findsOneWidget);
    expect(find.textContaining('separate from the voice and search models'), findsOneWidget);
  });

  testWidgets('a browser without the Prompt API says so', (tester) async {
    await pump(
      tester,
      pref: InferencePreference.onDeviceWithCloudFallback,
      bridge: FakeHybridBridge(status: const HybridUnsupported(kHybridNoPromptApi)),
    );
    expect(find.textContaining("doesn't offer an on-device language model"), findsOneWidget);
  });
}
