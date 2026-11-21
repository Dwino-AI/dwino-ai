import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/app_config_provider.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/firestore/firestore_profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/account/privacy_settings.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  late FakeFirebaseFirestore db;

  Future<void> pump(WidgetTester tester, {bool minor = false}) async {
    setWindow(tester, const Size(800, 1200));
    SharedPreferences.setMockInitialValues({'consent.analytics': true, 'consent.crashReports': true});
    db = FakeFirebaseFirestore();
    await db.doc('users/u1/consents/a1').set({'type': 'analytics', 'version': '1'});
    await db.doc('users/u1/consents/c1').set({'type': 'crash_reports', 'version': '1'});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
          appConfigProvider.overrideWithValue(const AppConfig.production()),
          remoteSettingsServiceProvider.overrideWithValue(
            RemoteSettingsService(
              repository: FakeConfigRepository(),
              store: MemoryLastValidStore(),
              defaults: defaultSettings,
              minFetchInterval: Duration.zero,
            ),
          ),
          currentUidProvider.overrideWithValue('u1'),
          profileRepositoryProvider.overrideWithValue(FirestoreProfileRepository(FirestoreRefs(db))),
          needsParentalConsentProvider.overrideWithValue(minor),
        ],
        child: testApp(
          Builder(
            builder: (context) => TextButton(onPressed: () => showPrivacySettings(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('turning crash reports off withdraws only that consent and keeps usage statistics on', (tester) async {
    await pump(tester);
    expect(tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).map((s) => s.value), [true, true]);
    await tester.tap(find.text('Crash reports'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(PrivacySettingsSheet)));
    final consent = container.read(telemetryConsentProvider);
    expect((consent.analytics, consent.crashReports), (true, false));
    expect((await db.doc('users/u1/consents/c1').get()).data()!['withdrawnAt'], isNotNull);
    expect((await db.doc('users/u1/consents/a1').get()).data()!.containsKey('withdrawnAt'), isFalse);
    // Turning it back on appends a new record.
    await tester.tap(find.text('Crash reports'));
    await tester.pumpAndSettle();
    final records = (await db.collection('users/u1/consents').get()).docs.where(
      (d) => d['type'] == wireName(ConsentType.crashReports),
    );
    expect(records, hasLength(2));
    expect(container.read(telemetryConsentProvider).crashReports, isTrue);
  });

  testWidgets('switches are locked for a minor without parental consent', (tester) async {
    await pump(tester, minor: true);
    expect(tester.widgetList<SwitchListTile>(find.byType(SwitchListTile)).every((s) => s.onChanged == null), isTrue);
    expect(find.textContaining('A parent or guardian must agree'), findsOneWidget);
  });
}
