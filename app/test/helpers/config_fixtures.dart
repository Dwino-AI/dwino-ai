import 'dart:convert';
import 'dart:io';

import 'package:dwino_ai/core/remote_config/default_config.dart';
import 'package:dwino_ai/core/remote_config/remote_settings.dart';

/// The bundled defaults, read from the asset file.
final String defaultConfigJson = File('assets/config/config_default.json').readAsStringSync();

final Map<String, Object?> defaultConfigMap = jsonDecode(defaultConfigJson) as Map<String, Object?>;

final RemoteSettings defaultSettings = DefaultConfig.parse(defaultConfigJson);

/// A deep copy of one default section as a mutable map.
Map<String, Object?> sectionCopy(ConfigSection section) =>
    jsonDecode(jsonEncode(defaultConfigMap[section.parameter])) as Map<String, Object?>;

/// A valid section that differs from the default.
String validVariant(ConfigSection section) {
  final m = sectionCopy(section);
  switch (section) {
    case ConfigSection.models:
      ((m['roles'] as Map)['tutor_llm'] as Map)['timeoutMs'] = 45000;
    case ConfigSection.pricing:
      ((m['models'] as Map)['gemini-4-hydrogen'] as Map)['priceVersion'] = 'variant-2';
    case ConfigSection.credits:
      m['lowBalanceMicro'] = 123456;
    case ConfigSection.limits:
      m['dailyRequestsPerUser'] = 77;
    case ConfigSection.thresholds:
      m['transcriptionThreshold'] = 5;
    case ConfigSection.flags:
      (m['flags'] as Map)['tutor'] = false;
    case ConfigSection.app:
      m['minSchemaVersion'] = 2;
    case ConfigSection.consent:
      m['termsVersion'] = 'terms-v2';
    case ConfigSection.browserSupport:
      m['chrome'] = '120.0';
  }
  return jsonEncode(m);
}

/// A section that fails validation (a required key is removed).
String malformed(ConfigSection section) {
  final m = sectionCopy(section);
  switch (section) {
    case ConfigSection.models:
      (m['roles'] as Map).remove('tutor_tts');
    case ConfigSection.pricing:
      m.remove('tokenRatios');
    case ConfigSection.credits:
      m.remove('initialGrantMicro');
    case ConfigSection.limits:
      m['turnVideoMaxBytes'] = 'big';
    case ConfigSection.thresholds:
      m['transcriptionThreshold'] = 99;
    case ConfigSection.flags:
      (m['flags'] as Map)['tutor'] = 'maybe';
    case ConfigSection.app:
      m.remove('versions');
    case ConfigSection.consent:
      m['consentAge'] = 1;
    case ConfigSection.browserSupport:
      m['safari'] = 'newest';
  }
  return jsonEncode(m);
}

/// A section from a newer schema version than this build supports.
String tooNew(ConfigSection section) => jsonEncode({...sectionCopy(section), 'v': 2});
