import 'dart:math';

import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';

enum FetchedState { valid, malformed, missing, tooNew }

enum CachedState { none, valid, malformed }

/// What the validators produce for one section's raw value, as a comparable object.
Object parsed(ConfigSection s, String raw) {
  switch (s) {
    case ConfigSection.models:
      return (parseSection(raw, parseModels) as SectionValid).value as Object;
    case ConfigSection.pricing:
      return (parseSection(raw, parsePricing) as SectionValid).value as Object;
    case ConfigSection.credits:
      return (parseSection(raw, parseCredits) as SectionValid).value as Object;
    case ConfigSection.limits:
      return (parseSection(raw, parseLimits) as SectionValid).value as Object;
    case ConfigSection.thresholds:
      return (parseSection(raw, parseThresholds) as SectionValid).value as Object;
    case ConfigSection.flags:
      return (parseSection(raw, (j) => parseFlags(j, defaults: defaultSettings.flags.values)) as SectionValid).value as Object;
    case ConfigSection.app:
      return (parseSection(raw, parseApp) as SectionValid).value as Object;
    case ConfigSection.consent:
      return (parseSection(raw, parseConsent) as SectionValid).value as Object;
    case ConfigSection.browserSupport:
      return (parseSection(raw, parseBrowserSupport) as SectionValid).value as Object;
  }
}

Object sectionOf(RemoteSettings r, ConfigSection s) => switch (s) {
  ConfigSection.models => r.models,
  ConfigSection.pricing => r.pricing,
  ConfigSection.credits => r.credits,
  ConfigSection.limits => r.limits,
  ConfigSection.thresholds => r.thresholds,
  ConfigSection.flags => r.flags,
  ConfigSection.app => r.app,
  ConfigSection.consent => r.consent,
  ConfigSection.browserSupport => r.browserSupport,
};

String? fetchedRaw(ConfigSection s, FetchedState f) => switch (f) {
  FetchedState.valid => validVariant(s),
  FetchedState.malformed => malformed(s),
  FetchedState.missing => null,
  FetchedState.tooNew => tooNew(s),
};

String? cachedRaw(ConfigSection s, CachedState c) => switch (c) {
  CachedState.none => null,
  CachedState.valid => validVariant(s),
  CachedState.malformed => malformed(s),
};

void main() {
  final resolver = RemoteSettingsResolver(defaultSettings);
  final sections = ConfigSection.values;

  // Feature: dwino-ai-platform, Property 54: Remote configuration parsing and fallback
  property('Feature: dwino-ai-platform, Property 54: Each section resolves to fetched, else last valid, else default', () {
    final perSection = list(combine2(constantFrom(FetchedState.values), constantFrom(CachedState.values)), minLength: 9, maxLength: 9);
    forAll(perSection, (states) {
      final fetched = {for (var i = 0; i < 9; i++) sections[i]: fetchedRaw(sections[i], states[i].$1)};
      final cached = {for (var i = 0; i < 9; i++) sections[i]: cachedRaw(sections[i], states[i].$2)};
      final result = resolver.resolve(fetched: (s) => fetched[s], lastValid: (s) => cached[s]);

      for (var i = 0; i < 9; i++) {
        final s = sections[i];
        final (f, c) = states[i];
        final Object expected;
        final SectionSource source;
        if (f == FetchedState.valid) {
          expected = parsed(s, fetched[s]!);
          source = SectionSource.fetched;
        } else if (c == CachedState.valid) {
          expected = parsed(s, cached[s]!);
          source = SectionSource.lastValid;
        } else {
          expected = sectionOf(defaultSettings, s);
          source = SectionSource.defaults;
        }
        expect(sectionOf(result.settings, s), expected, reason: s.parameter);
        expect(result.sources[s], source, reason: s.parameter);
        // Only a malformed fetched section is reported (not missing, not newer).
        expect(result.invalid.contains(s), f == FetchedState.malformed, reason: s.parameter);
        expect(result.newValid.containsKey(s), f == FetchedState.valid);
      }
    });
  });

  property('Feature: dwino-ai-platform, Property 54: One malformed section never changes another', () {
    forAll(combine2(constantFrom(sections), constantFrom(FetchedState.values)), (v) {
      final (changed, state) = v;
      final baseline = resolver.resolve(fetched: (s) => validVariant(s), lastValid: (_) => null);
      final mixed = resolver.resolve(
        fetched: (s) => s == changed ? fetchedRaw(s, state) : validVariant(s),
        lastValid: (_) => null,
      );
      for (final s in sections.where((s) => s != changed)) {
        expect(sectionOf(mixed.settings, s), sectionOf(baseline.settings, s), reason: '${s.parameter} changed with ${changed.parameter} $state');
      }
    });
  });

  // The same property for model availability: a model without a price entry is unavailable.
  property('Feature: dwino-ai-platform, Property 54: Every enabled model has a price entry or is reported unavailable', () {
    forAll(
      combine3(
        list(boolean(), minLength: 5, maxLength: 5), // enabled per role
        list(boolean(), minLength: 2, maxLength: 2), // priced: text model, tts model
        list(integer(min: -1, max: 4), minLength: 5, maxLength: 5), // fallback role index per role, -1 = none
      ),
      (v) {
        final (enabled, priced, fallbackIndex) = v;
        final base = defaultSettings;
        final roles = ModelRole.values;
        final entries = <ModelRole, ModelEntry>{};
        for (var i = 0; i < roles.length; i++) {
          final old = base.models.roles[roles[i]]!;
          // Only fall back to roles with a higher index, so the chain has no cycle.
          final f = fallbackIndex[i];
          entries[roles[i]] = ModelEntry(
            modelId: old.modelId,
            enabled: enabled[i],
            maxOutputTokens: old.maxOutputTokens,
            timeoutMs: old.timeoutMs,
            fallbackRole: f > i ? roles[f] : null,
            inputModalities: old.inputModalities,
            streaming: old.streaming,
          );
        }
        final prices = {
          if (priced[0]) 'gemini-4-hydrogen': base.pricing.models['gemini-4-hydrogen']!,
          if (priced[1]) 'gemini-3.8-flash-lite-tts': base.pricing.models['gemini-3.8-flash-lite-tts']!,
        };
        final settings = RemoteSettings(
          models: ModelsConfig(roles: entries),
          pricing: PricingConfig(models: prices, tokenRatios: base.pricing.tokenRatios),
          credits: base.credits,
          limits: base.limits,
          thresholds: base.thresholds,
          flags: base.flags,
          app: base.app,
          consent: base.consent,
          browserSupport: base.browserSupport,
        );
        for (final role in roles) {
          final entry = entries[role]!;
          expect(settings.isModelAvailable(role), entry.enabled && prices.containsKey(entry.modelId));
          final usable = settings.usableModel(role);
          if (usable != null) {
            expect(usable.enabled && prices.containsKey(usable.modelId), isTrue);
          }
          // The usable model is the role's own when available, otherwise the first available fallback.
          ModelRole? walk = role;
          ModelEntry? expected;
          while (walk != null) {
            if (settings.isModelAvailable(walk)) {
              expected = entries[walk];
              break;
            }
            walk = entries[walk]!.fallbackRole;
          }
          expect(usable, expected);
        }
      },
    );
  });

  group('service', () {
    late FakeConfigRepository repo;
    late MemoryLastValidStore store;
    late DateTime now;
    late RemoteSettingsService service;

    void publishAll(String Function(ConfigSection) raw) {
      for (final s in sections) {
        repo.remote[s.parameter] = raw(s);
      }
    }

    setUp(() async {
      repo = FakeConfigRepository();
      store = MemoryLastValidStore();
      now = DateTime.utc(2026, 1, 1, 12);
      service = RemoteSettingsService(
        repository: repo,
        store: store,
        defaults: defaultSettings,
        minFetchInterval: const Duration(minutes: 15),
        now: () => now,
        random: Random(1),
      );
      await service.initialize();
    });

    test('starts from the defaults with no network call and applies the flavor fetch interval', () {
      expect(service.current, defaultSettings);
      expect(repo.fetchCalls, 0);
      expect(repo.configuredMinInterval, const Duration(minutes: 15));
    });

    test('starts from values already cached on the device', () async {
      repo.active[ConfigSection.limits.parameter] = validVariant(ConfigSection.limits);
      final fresh = RemoteSettingsService(repository: repo, store: store, defaults: defaultSettings, minFetchInterval: Duration.zero);
      await fresh.initialize();
      expect(fresh.current.limits.dailyRequestsPerUser, 77);
    });

    test('a fetched configuration waits until the next screen transition and in-flight requests keep their values', () async {
      final inFlight = service.current; // a request captured the settings when it started
      publishAll(validVariant);
      expect(await service.fetch(force: true), isTrue);
      expect(service.hasPending, isTrue);
      expect(service.current, inFlight, reason: 'not activated yet');

      final changes = <RemoteSettings>[];
      service.changes.listen(changes.add);
      expect(service.activatePending(), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(service.current.limits.dailyRequestsPerUser, 77);
      expect(changes, [service.current]);
      // The captured object is unchanged.
      expect(inFlight.limits.dailyRequestsPerUser, defaultSettings.limits.dailyRequestsPerUser);
      expect(inFlight.credits, defaultSettings.credits);
      expect(service.activatePending(), isFalse);
    });

    test('a malformed fetch keeps the last valid value, is reported once by section name, and valid sections still apply', () async {
      publishAll(validVariant);
      await service.fetch(force: true);
      service.activatePending();

      final reported = <ConfigSection>[];
      service.invalidSections.listen(reported.add);
      repo.remote[ConfigSection.limits.parameter] = malformed(ConfigSection.limits);
      repo.remote[ConfigSection.consent.parameter] = validVariant(ConfigSection.consent).replaceAll('terms-v2', 'terms-v3');
      await service.fetch(force: true);
      await service.fetch(force: true); // the same malformed value is not reported again
      service.activatePending();
      await Future<void>.delayed(Duration.zero);

      expect(service.current.limits.dailyRequestsPerUser, 77, reason: 'last valid value kept');
      expect(service.current.consent.termsVersion, 'terms-v3');
      expect(reported, [ConfigSection.limits]);
    });

    test('last valid values are persisted and used after a restart with an invalid cache', () async {
      publishAll(validVariant);
      await service.fetch(force: true);
      expect(store.read(ConfigSection.credits), isNotNull);

      final restarted = FakeConfigRepository()..active[ConfigSection.credits.parameter] = malformed(ConfigSection.credits);
      final next = RemoteSettingsService(repository: restarted, store: store, defaults: defaultSettings, minFetchInterval: Duration.zero);
      await next.initialize();
      expect(next.current.credits.lowBalanceMicro, 123456);
    });

    test('a failed fetch keeps the current values and backs off with jitter up to one hour', () async {
      repo.fetchError = Exception('offline');
      expect(await service.fetch(force: true), isFalse);
      final calls = repo.fetchCalls;
      expect(await service.fetch(), isFalse);
      expect(repo.fetchCalls, calls, reason: 'inside the backoff window no request is made');

      var delay = Duration.zero;
      for (var i = 0; i < 40; i++) {
        final before = now;
        await service.fetch(force: true);
        // Find the retry time by probing: advance until a non-forced fetch hits the repository.
        var probe = 0;
        while (true) {
          final c = repo.fetchCalls;
          await service.fetch();
          if (repo.fetchCalls > c) break;
          now = now.add(const Duration(minutes: 1));
          probe++;
          if (probe > 61) fail('backoff exceeded one hour');
        }
        delay = now.difference(before);
      }
      expect(delay <= const Duration(hours: 1, minutes: 1), isTrue);
      expect(service.current, defaultSettings);

      repo.fetchError = null;
      publishAll(validVariant);
      expect(await service.fetch(force: true), isTrue);
    });

    test('a successful fetch waits for the minimum interval before the next one', () async {
      publishAll(validVariant);
      await service.fetch(force: true);
      final calls = repo.fetchCalls;
      await service.onForeground();
      expect(repo.fetchCalls, calls);
      now = now.add(const Duration(minutes: 16));
      await service.onForeground();
      expect(repo.fetchCalls, calls + 1);
    });

    test('real-time updates trigger a fetch', () async {
      service.listenForUpdates();
      publishAll(validVariant);
      repo.updates.add({'cfg_limits'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.fetchCalls, 1);
      expect(service.hasPending, isTrue);
    });

    test('concurrent fetches share one request', () async {
      publishAll(validVariant);
      final a = service.fetch(force: true);
      final b = service.fetch(force: true);
      await Future.wait([a, b]);
      expect(repo.fetchCalls, 1);
    });

    test('a section from a newer schema version is ignored and nothing is reported', () async {
      final reported = <ConfigSection>[];
      service.invalidSections.listen(reported.add);
      repo.remote[ConfigSection.limits.parameter] = tooNew(ConfigSection.limits);
      await service.fetch(force: true);
      expect(service.hasPending, isFalse);
      expect(service.current, defaultSettings);
      expect(reported, isEmpty);
    });
  });
}
