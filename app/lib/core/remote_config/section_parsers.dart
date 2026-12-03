import 'dart:convert';

import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_log.dart';

/// Upper bound of every credit amount in Remote_Config: 2^50. Written as a number, not as `1 << 50`: on the web a
/// shift by 32 or more does not give the Dart result, and this bound would be 0 there.
const int kMaxMicroCredits = 1125899906842624;

/// Upper bound of a model file size: 2^40 bytes (same reason).
const int kMaxFileBytes = 1099511627776;

/// Highest section version (`v`) this build understands.
const int kSupportedConfigVersion = 1;

/// A validation failure. Messages name the path and the rule only, never a value.
class ConfigException implements Exception {
  final String path;
  final String reason;
  const ConfigException(this.path, this.reason);

  @override
  String toString() => '$path: $reason';
}

/// Typed access to one JSON object with range checks. Unknown keys are ignored, so a newer server can add fields.
class _Obj {
  final Map<String, Object?> map;
  final String path;
  const _Obj(this.map, this.path);

  factory _Obj.of(Object? value, String path) {
    if (value is Map) return _Obj(Map<String, Object?>.from(value), path);
    throw ConfigException(path, 'expected an object');
  }

  String _at(String key) => path.isEmpty ? key : '$path.$key';

  Object? _raw(String key) {
    if (!map.containsKey(key) || map[key] == null) throw ConfigException(_at(key), 'required');
    return map[key];
  }

  bool has(String key) => map[key] != null;

  int integer(String key, {int? min, int? max}) {
    final v = _raw(key);
    if (v is! int) throw ConfigException(_at(key), 'expected an integer');
    if (min != null && v < min) throw ConfigException(_at(key), 'below $min');
    if (max != null && v > max) throw ConfigException(_at(key), 'above $max');
    return v;
  }

  double number(String key, {double? min, double? max}) {
    final v = _raw(key);
    if (v is! num || !v.isFinite) throw ConfigException(_at(key), 'expected a number');
    final d = v.toDouble();
    if (min != null && d < min) throw ConfigException(_at(key), 'below $min');
    if (max != null && d > max) throw ConfigException(_at(key), 'above $max');
    return d;
  }

  bool boolean(String key) {
    final v = _raw(key);
    if (v is! bool) throw ConfigException(_at(key), 'expected a boolean');
    return v;
  }

  String string(String key, {int maxLength = 512, RegExp? pattern}) {
    final v = _raw(key);
    if (v is! String || v.isEmpty) throw ConfigException(_at(key), 'expected a non-empty string');
    if (v.length > maxLength) throw ConfigException(_at(key), 'too long');
    if (pattern != null && !pattern.hasMatch(v)) throw ConfigException(_at(key), 'invalid format');
    return v;
  }

  _Obj object(String key) => _Obj.of(_raw(key), _at(key));

  List<Object?> list(String key, {int maxLength = 64}) {
    final v = _raw(key);
    if (v is! List) throw ConfigException(_at(key), 'expected a list');
    if (v.length > maxLength) throw ConfigException(_at(key), 'too many items');
    return v;
  }
}

final RegExp _semver = RegExp(r'^\d+\.\d+(\.\d+)?$');
final RegExp _sha256 = RegExp(r'^[0-9a-f]{64}$');

/// Compares dotted numeric versions (`1.2`, `16.4.1`). Missing parts count as zero.
int compareVersions(String a, String b) {
  final pa = a.split('.').map(int.parse).toList();
  final pb = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

// ---- the parsers: one per section, over the already decoded object ----

ModelsConfig parseModels(Map<String, Object?> json) {
  final roles = _Obj.of(json, '').object('roles');
  final entries = <ModelRole, ModelEntry>{};
  for (final role in ModelRole.values) {
    final o = roles.object(role.wire);
    final fallbackWire = o.map['fallbackRole'];
    ModelRole? fallback;
    if (fallbackWire != null) {
      fallback = fallbackWire is String ? ModelRole.fromWire(fallbackWire) : null;
      if (fallback == null) throw ConfigException('roles.${role.wire}.fallbackRole', 'unknown role');
    }
    final modalities = <Modality>{};
    for (final m in o.list('inputModalities', maxLength: 8)) {
      final modality = Modality.values.where((v) => v.name == m).firstOrNull;
      if (modality == null) throw ConfigException('roles.${role.wire}.inputModalities', 'unknown modality');
      modalities.add(modality);
    }
    entries[role] = ModelEntry(
      modelId: o.string('modelId', maxLength: 128),
      enabled: o.boolean('enabled'),
      maxOutputTokens: o.integer('maxOutputTokens', min: 0, max: 1000000),
      timeoutMs: o.integer('timeoutMs', min: 1000, max: 600000),
      fallbackRole: fallback,
      inputModalities: modalities,
      streaming: o.boolean('streaming'),
    );
  }
  // Cross-field rules: a role never falls back to itself, and fallback chains have no cycle.
  for (final role in ModelRole.values) {
    final seen = <ModelRole>{role};
    var next = entries[role]!.fallbackRole;
    while (next != null) {
      if (!seen.add(next)) throw ConfigException('roles.${role.wire}.fallbackRole', 'fallback cycle');
      next = entries[next]!.fallbackRole;
    }
  }
  // Optional, so a server that does not set it keeps the default (Gemini Developer API).
  var backend = AiBackend.googleAi;
  final root = _Obj.of(json, '');
  if (root.has('aiBackend')) {
    final parsed = AiBackend.fromWire(root.string('aiBackend', maxLength: 40));
    if (parsed == null) throw const ConfigException('aiBackend', 'unknown backend');
    backend = parsed;
  }
  return ModelsConfig(roles: entries, aiBackend: backend);
}

PricingConfig parsePricing(Map<String, Object?> json) {
  final root = _Obj.of(json, '');
  final models = root.object('models');
  final prices = <String, ModelPrice>{};
  for (final modelId in models.map.keys) {
    final o = models.object(modelId);
    final effective = DateTime.tryParse(o.string('effectiveFrom', maxLength: 40));
    if (effective == null) throw ConfigException('models.$modelId.effectiveFrom', 'invalid date');
    final ratesObj = o.object('rates');
    final rates = <RateKind, Rate>{};
    for (final kind in RateKind.values) {
      final r = ratesObj.object(kind.name);
      final unit = PriceUnit.fromWire(r.string('unit', maxLength: 40));
      if (unit == null) throw ConfigException('models.$modelId.rates.${kind.name}.unit', 'unknown unit');
      rates[kind] = Rate(
        unit: unit,
        microCredits: r.integer('microCredits', min: 0, max: kMaxMicroCredits),
      );
    }
    prices[modelId] = ModelPrice(
      priceVersion: o.string('priceVersion', maxLength: 64),
      effectiveFrom: effective.toUtc(),
      rates: rates,
    );
  }
  final ratios = root.object('tokenRatios');
  return PricingConfig(
    models: prices,
    tokenRatios: TokenRatios(
      videoTokensPerSecond: ratios.number('videoTokensPerSecond', min: 0.001, max: 100000),
      audioTokensPerSecond: ratios.number('audioTokensPerSecond', min: 0.001, max: 100000),
      imageTokensPerTile: ratios.number('imageTokensPerTile', min: 0.001, max: 100000),
      charactersPerToken: ratios.number('charactersPerToken', min: 0.1, max: 100),
    ),
  );
}

CreditsConfig parseCredits(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  final maxReservation = o.integer('maxReservationMicro', min: 1, max: kMaxMicroCredits);
  final confirm = o.integer('confirmCostThresholdMicro', min: 0, max: kMaxMicroCredits);
  if (confirm > maxReservation) throw const ConfigException('confirmCostThresholdMicro', 'above maxReservationMicro');
  return CreditsConfig(
    lowBalanceMicro: o.integer('lowBalanceMicro', min: 0, max: kMaxMicroCredits),
    reservationTtlSeconds: o.integer('reservationTtlSeconds', min: 30, max: 86400),
    reservationMarginPct: o.integer('reservationMarginPct', min: 0, max: 500),
    maxReservationMicro: maxReservation,
    overrunCapPct: o.integer('overrunCapPct', min: 0, max: 500),
    unreportedChargePct: o.integer('unreportedChargePct', min: 0, max: 100),
    confirmCostThresholdMicro: confirm,
    teacherShardCount: o.integer('teacherShardCount', min: 1, max: 64),
    lateAdjustmentWindowHours: o.integer('lateAdjustmentWindowHours', min: 0, max: 24 * 30),
    anomalyRatioMin: o.number('anomalyRatioMin', min: 0, max: 10),
  );
}

LimitsConfig parseLimits(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  return LimitsConfig(
    dailyRequestsPerUser: o.integer('dailyRequestsPerUser', min: 1, max: 1000000),
    dailyRequestsPerWorkspace: o.integer('dailyRequestsPerWorkspace', min: 1, max: 10000000),
    reservationsPerMinute: o.integer('reservationsPerMinute', min: 1, max: 10000),
    uploadMaxBytes: o.integer('uploadMaxBytes', min: 1, max: 2147483648),
    turnVideoMaxBytes: o.integer('turnVideoMaxBytes', min: 1024, max: 900 * 1024),
    turnMaxSeconds: o.integer('turnMaxSeconds', min: 5, max: 600),
    companionResultMaxBytes: o.integer('companionResultMaxBytes', min: 1024, max: 900 * 1024),
  );
}

ThresholdsConfig parseThresholds(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  final vad = o.object('vad');
  final turn = o.object('turnDetector');
  final selfTest = o.object('selfTest');
  final game = o.object('game');
  final durationMin = selfTest.number('durationRatioMin', min: 0.01, max: 1);
  final durationMax = selfTest.number('durationRatioMax', min: 1, max: 100);
  return ThresholdsConfig(
    transcriptionThreshold: o.integer('transcriptionThreshold', min: 1, max: 10),
    vad: VadThresholds(
      threshold: vad.number('threshold', min: 0.01, max: 0.99),
      minSpeechMs: vad.integer('minSpeechMs', min: 0, max: 10000),
      minSilenceMs: vad.integer('minSilenceMs', min: 100, max: 10000),
    ),
    turnDetector: TurnDetectorThresholds(
      threshold: turn.number('threshold', min: 0.01, max: 0.99),
      unfinishedTimeoutMs: turn.integer('unfinishedTimeoutMs', min: 500, max: 60000),
      fallbackSilenceMs: turn.integer('fallbackSilenceMs', min: 200, max: 10000),
    ),
    selfTest: SelfTestThresholds(
      silenceRmsFloor: selfTest.number('silenceRmsFloor', min: 0, max: 1),
      speechSilenceSeparation: selfTest.number('speechSilenceSeparation', min: 0.01, max: 1),
      durationRatioMin: durationMin,
      durationRatioMax: durationMax,
    ),
    game: GameScores(
      flagFalse: game.integer('flagFalse', min: -1000, max: 1000),
      flagFalseWithReason: game.integer('flagFalseWithReason', min: -1000, max: 1000),
      confirmTrue: game.integer('confirmTrue', min: -1000, max: 1000),
      wrongJudgement: game.integer('wrongJudgement', min: -1000, max: 1000),
      wrongAnswerToTutor: game.integer('wrongAnswerToTutor', min: -1000, max: 1000),
      correctAnswerToTutor: game.integer('correctAnswerToTutor', min: -1000, max: 1000),
    ),
  );
}

/// A flag that is absent keeps the value from [defaults]; a flag of the wrong type invalidates the section.
FlagsConfig parseFlags(Map<String, Object?> json, {required Map<Flag, bool> defaults}) {
  final o = _Obj.of(json, '');
  final flags = o.object('flags');
  final values = <Flag, bool>{};
  for (final flag in Flag.values) {
    values[flag] = flags.has(flag.name) ? flags.boolean(flag.name) : (defaults[flag] ?? false);
  }
  return FlagsConfig(values: values);
}

AppSection parseApp(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  final versions = <AppPlatform, VersionRequirement>{};
  final byPlatform = o.object('versions');
  for (final platform in AppPlatform.values) {
    final v = byPlatform.object(platform.name);
    final min = v.string('minVersion', maxLength: 20, pattern: _semver);
    final recommended = v.string('recommendedVersion', maxLength: 20, pattern: _semver);
    if (compareVersions(recommended, min) < 0) {
      throw ConfigException('versions.${platform.name}', 'recommendedVersion below minVersion');
    }
    versions[platform] = VersionRequirement(minVersion: min, recommendedVersion: recommended);
  }
  final pack = <ModelPackFile>[];
  final ids = <String>{};
  final files = o.list('modelPack', maxLength: 32);
  for (var i = 0; i < files.length; i++) {
    final f = _Obj.of(files[i], 'modelPack[$i]');
    final url = f.string('url', maxLength: 1024);
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw ConfigException('modelPack[$i].url', 'expected an https url');
    }
    final id = f.string('id', maxLength: 128);
    if (!ids.add(id)) throw ConfigException('modelPack[$i].id', 'duplicate id');
    pack.add(
      ModelPackFile(
        id: id,
        url: url,
        sha256: f.string('sha256', maxLength: 64, pattern: _sha256),
        sizeBytes: f.integer('sizeBytes', min: 1, max: kMaxFileBytes),
        required: f.boolean('required'),
      ),
    );
  }
  return AppSection(
    versions: versions,
    minSchemaVersion: o.integer('minSchemaVersion', min: 1, max: 1000),
    maintenanceMessageKey: o.string('maintenanceMessageKey', maxLength: 64),
    modelPack: pack,
  );
}

ConsentConfig parseConsent(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  final minimum = o.integer('minimumAge', min: 1, max: 30);
  final consent = o.integer('consentAge', min: 1, max: 30);
  if (consent < minimum) throw const ConfigException('consentAge', 'below minimumAge');
  return ConsentConfig(
    minimumAge: minimum,
    consentAge: consent,
    termsVersion: o.string('termsVersion', maxLength: 64),
    privacyVersion: o.string('privacyVersion', maxLength: 64),
  );
}

BrowserSupportConfig parseBrowserSupport(Map<String, Object?> json) {
  final o = _Obj.of(json, '');
  return BrowserSupportConfig(
    minVersions: {
      for (final browser in ['chrome', 'edge', 'firefox', 'safari'])
        browser: o.string(browser, maxLength: 20, pattern: _semver),
    },
  );
}

// ---- section envelope ----

/// What happened to one section of a fetched configuration.
sealed class SectionOutcome<T> {
  const SectionOutcome();
}

final class SectionValid<T> extends SectionOutcome<T> {
  final T value;
  const SectionValid(this.value);
}

/// The parameter is absent or empty.
final class SectionMissing<T> extends SectionOutcome<T> {
  const SectionMissing();
}

/// The section's `v` is higher than this build supports. The previous value is kept and nothing is reported.
final class SectionTooNew<T> extends SectionOutcome<T> {
  final int version;
  const SectionTooNew(this.version);
}

/// The section is malformed. [error] names the path and the rule, never a value.
final class SectionInvalid<T> extends SectionOutcome<T> {
  final String error;
  const SectionInvalid(this.error);
}

/// Decodes a raw Remote_Config string and validates it with [parse]. Never throws.
SectionOutcome<T> parseSection<T>(String? raw, T Function(Map<String, Object?> json) parse) {
  if (raw == null || raw.trim().isEmpty) return const SectionMissing();
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const SectionInvalid('expected an object');
    final json = Map<String, Object?>.from(decoded);
    final v = json['v'];
    if (v is! int || v < 1) return const SectionInvalid('v: expected a positive integer');
    if (v > kSupportedConfigVersion) return SectionTooNew(v);
    return SectionValid(parse(json));
  } on ConfigException catch (e, s) {
    AppLog.error(.configInvalid, error: e, stackTrace: s);
    return SectionInvalid(e.toString());
  } on FormatException catch (e, s) {
    AppLog.error(.configInvalid, error: e, stackTrace: s);
    return const SectionInvalid('not valid JSON');
  } catch (e, s) {
    AppLog.error(.configInvalid, error: e, stackTrace: s);
    // A validator must never crash the app on malformed input.
    return const SectionInvalid('unexpected error');
  }
}
