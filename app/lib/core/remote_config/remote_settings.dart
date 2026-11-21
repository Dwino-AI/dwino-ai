import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part '../../generated/core/remote_config/remote_settings.freezed.dart';

/// Remote_Config parameter names, one JSON parameter per section.
enum ConfigSection {
  models('cfg_models'),
  pricing('cfg_pricing'),
  credits('cfg_credits'),
  limits('cfg_limits'),
  thresholds('cfg_thresholds'),
  flags('cfg_flags'),
  app('cfg_app'),
  consent('cfg_consent'),
  browserSupport('cfg_browser_support');

  final String parameter;
  const ConfigSection(this.parameter);
}

/// The whole validated configuration. Immutable: a request that captured one keeps its models, prices and limits
/// even when a newer configuration is activated meanwhile.
@freezed
abstract class RemoteSettings with _$RemoteSettings {
  const RemoteSettings._();

  const factory RemoteSettings({
    required ModelsConfig models,
    required PricingConfig pricing,
    required CreditsConfig credits,
    required LimitsConfig limits,
    required ThresholdsConfig thresholds,
    required FlagsConfig flags,
    required AppSection app,
    required ConsentConfig consent,
    required BrowserSupportConfig browserSupport,
  }) = _RemoteSettings;

  /// A model is available when it is enabled and has a price entry. Without a price it cannot be charged, so it
  /// is treated as unavailable and its fallback role is used.
  bool isModelAvailable(ModelRole role) {
    final entry = models.roles[role];
    return entry != null && entry.enabled && pricing.models.containsKey(entry.modelId);
  }

  /// The entry that serves [role]: its own model while available, otherwise the first available entry along the
  /// fallback chain, otherwise null.
  ModelEntry? usableModel(ModelRole role) {
    ModelRole? current = role;
    final visited = <ModelRole>{};
    while (current != null && visited.add(current)) {
      if (isModelAvailable(current)) return models.roles[current];
      current = models.roles[current]?.fallbackRole;
    }
    return null;
  }

  bool flag(Flag flag) => flags.isOn(flag);
}

/// Where a section's value came from.
enum SectionSource { fetched, lastValid, defaults }

/// The configuration plus how each section was resolved.
class ResolvedConfig {
  final RemoteSettings settings;
  final Map<ConfigSection, SectionSource> sources;

  /// Sections whose fetched value was malformed (reported once as `config_invalid`, section name only).
  final Set<ConfigSection> invalid;

  /// Raw JSON of each section that came from the fetch and is valid, to store as the new last valid value.
  final Map<ConfigSection, String> newValid;

  const ResolvedConfig({
    required this.settings,
    required this.sources,
    required this.invalid,
    required this.newValid,
  });
}

/// Pure resolution: for each section the fetched value when valid, else the last valid value, else the default.
/// A malformed section never affects another one.
class RemoteSettingsResolver {
  final RemoteSettings defaults;
  const RemoteSettingsResolver(this.defaults);

  ResolvedConfig resolve({
    required String? Function(ConfigSection section) fetched,
    required String? Function(ConfigSection section) lastValid,
  }) {
    final sources = <ConfigSection, SectionSource>{};
    final invalid = <ConfigSection>{};
    final newValid = <ConfigSection, String>{};

    T pick<T>(ConfigSection section, T Function(Map<String, Object?>) parse, T fallback) {
      final fetchedRaw = fetched(section);
      final outcome = parseSection<T>(fetchedRaw, parse);
      switch (outcome) {
        case SectionValid<T>(:final value):
          sources[section] = SectionSource.fetched;
          newValid[section] = fetchedRaw!;
          return value;
        case SectionInvalid<T>():
          invalid.add(section);
        case SectionMissing<T>() || SectionTooNew<T>():
          break;
      }
      final cached = parseSection<T>(lastValid(section), parse);
      if (cached is SectionValid<T>) {
        sources[section] = SectionSource.lastValid;
        return cached.value;
      }
      sources[section] = SectionSource.defaults;
      return fallback;
    }

    final settings = RemoteSettings(
      models: pick(ConfigSection.models, parseModels, defaults.models),
      pricing: pick(ConfigSection.pricing, parsePricing, defaults.pricing),
      credits: pick(ConfigSection.credits, parseCredits, defaults.credits),
      limits: pick(ConfigSection.limits, parseLimits, defaults.limits),
      thresholds: pick(ConfigSection.thresholds, parseThresholds, defaults.thresholds),
      flags: pick(ConfigSection.flags, (j) => parseFlags(j, defaults: defaults.flags.values), defaults.flags),
      app: pick(ConfigSection.app, parseApp, defaults.app),
      consent: pick(ConfigSection.consent, parseConsent, defaults.consent),
      browserSupport: pick(ConfigSection.browserSupport, parseBrowserSupport, defaults.browserSupport),
    );
    return ResolvedConfig(settings: settings, sources: sources, invalid: invalid, newValid: newValid);
  }
}
