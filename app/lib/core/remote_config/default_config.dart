import 'dart:convert';

import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart';

/// Parses the bundled `config_default.json` with the same validators as fetched values. The file is complete for
/// every section, so any failure is a bug in the build and is thrown.
abstract final class DefaultConfig {
  static const String assetPath = 'assets/config/config_default.json';

  /// The raw JSON of each section, as it would arrive from Remote_Config.
  static Map<ConfigSection, String> sectionsOf(String json) {
    final root = jsonDecode(json) as Map<String, Object?>;
    return {
      for (final section in ConfigSection.values)
        section: jsonEncode(
          root[section.parameter] ?? (throw StateError('config_default.json lacks ${section.parameter}')),
        ),
    };
  }

  static RemoteSettings parse(String json) {
    final raw = sectionsOf(json);
    T need<T>(ConfigSection section, T Function(Map<String, Object?>) parser) {
      final outcome = parseSection<T>(raw[section], parser);
      if (outcome is SectionValid<T>) return outcome.value;
      throw StateError(
        'config_default.json: ${section.parameter} is not valid (${outcome is SectionInvalid<T> ? outcome.error : 'version too new'})',
      );
    }

    // Defaults for the flag section's own missing flags are all off; the file lists every flag.
    return RemoteSettings(
      models: need(ConfigSection.models, parseModels),
      pricing: need(ConfigSection.pricing, parsePricing),
      credits: need(ConfigSection.credits, parseCredits),
      limits: need(ConfigSection.limits, parseLimits),
      thresholds: need(ConfigSection.thresholds, parseThresholds),
      flags: need(ConfigSection.flags, (j) => parseFlags(j, defaults: const {})),
      app: need(ConfigSection.app, parseApp),
      consent: need(ConfigSection.consent, parseConsent),
      browserSupport: need(ConfigSection.browserSupport, parseBrowserSupport),
    );
  }
}
