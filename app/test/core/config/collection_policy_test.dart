import 'package:dwino_ai/bootstrap/consent_storage.dart';
import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const prod = AppConfig.production();
  const staging = AppConfig.staging();
  const dev = AppConfig.dev();

  test('production collects each channel only after its own consent', () {
    final none = CollectionPolicy.resolve(prod, const StoredConsent());
    expect((none.analytics, none.crashlytics), (false, false));
    final analyticsOnly = CollectionPolicy.resolve(prod, const StoredConsent(analytics: true, crashReports: false));
    expect((analyticsOnly.analytics, analyticsOnly.crashlytics), (true, false));
    final crashOnly = CollectionPolicy.resolve(prod, const StoredConsent(analytics: false, crashReports: true));
    expect((crashOnly.analytics, crashOnly.crashlytics), (false, true));
    final undecidedCrash = CollectionPolicy.resolve(prod, const StoredConsent(analytics: true));
    expect(undecidedCrash.crashlytics, isFalse);
  });

  test('a refusal turns off only its own channel in staging', () {
    final p = CollectionPolicy.resolve(staging, const StoredConsent(crashReports: false));
    expect((p.analytics, p.crashlytics), (true, false));
  });

  test('the stored choices are kept separately, and an older single choice covers both until split', () async {
    SharedPreferences.setMockInitialValues({'consent.analytics': true});
    final prefs = await SharedPreferences.getInstance();
    final storage = ConsentStorage(prefs);
    expect((storage.read().analytics, storage.read().crashReports), (true, true));
    await storage.write(const StoredConsent(analytics: true, crashReports: false));
    expect((storage.read().analytics, storage.read().crashReports), (true, false));
    await storage.write(const StoredConsent());
    expect((storage.read().analytics, storage.read().crashReports), (null, null));
  });

  test('minors and explicit refusals disable everything in every environment', () {
    for (final c in [prod, staging, dev]) {
      for (final consent in [
        const StoredConsent(analytics: true, crashReports: true, blockedForMinor: true),
        const StoredConsent(analytics: false, crashReports: false),
      ]) {
        final p = CollectionPolicy.resolve(c, consent);
        expect(p.analytics || p.crashlytics, isFalse);
      }
    }
  });

  test('staging collects by default and dev has analytics off', () {
    expect(CollectionPolicy.resolve(staging, const StoredConsent()).analytics, isTrue);
    expect(CollectionPolicy.resolve(dev, const StoredConsent()).analytics, isFalse);
  });

  test('only dev and staging use the App Check debug provider', () {
    expect(dev.useAppCheckDebugProvider, isTrue);
    expect(staging.useAppCheckDebugProvider, isTrue);
    expect(prod.useAppCheckDebugProvider, isFalse);
  });

  test('remote config fetch intervals per environment', () {
    expect(dev.remoteConfigMinFetchInterval, Duration.zero);
    expect(staging.remoteConfigMinFetchInterval, const Duration(minutes: 15));
    expect(prod.remoteConfigMinFetchInterval, const Duration(hours: 3));
  });

  test('ServerClock applies the sampled offset and flags large skew', () {
    final t = DateTime.utc(2026, 1, 1, 12);
    final clock = ServerClock(deviceNow: () => t);
    clock.sample(
      serverTime: t.add(const Duration(minutes: 10)),
      requestSentAt: t,
      responseReceivedAt: t.add(const Duration(seconds: 2)),
    );
    expect(clock.offset, const Duration(minutes: 10) - const Duration(seconds: 1));
    expect(clock.isSkewed, isTrue);
    expect(clock.now().isAfter(t), isTrue);
    expect(clock.toDeviceTime(clock.now()), t);
  });
}
