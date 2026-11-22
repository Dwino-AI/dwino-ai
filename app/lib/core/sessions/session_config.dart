// What a Tutor_Session records about the configuration it started with (Requirement 18.2). Pure Dart.
import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// The model identifier that serves each role at this moment, by role wire name. A role with no usable model
/// (disabled, unpriced, no fallback) is left out. The map is fixed for the life of the session.
Map<String, String> resolveSessionModels(ModelsConfig models, PricingConfig pricing) {
  final out = <String, String>{};
  for (final role in ModelRole.values) {
    final selection = selectModel(role, models, pricing);
    if (selection != null) out[role.wire] = selection.entry.modelId;
  }
  return out;
}

/// A compact fingerprint of the models, price versions and generation settings the session started with
/// (`cfg1-` and 8 hex digits). Equal configurations give equal fingerprints.
String sessionConfigVersion(ModelsConfig models, PricingConfig pricing) {
  final parts = <String>[];
  for (final role in ModelRole.values) {
    final selection = selectModel(role, models, pricing);
    if (selection == null) continue;
    final e = selection.entry;
    final price = pricing.models[e.modelId]?.priceVersion ?? '';
    parts.add('${role.wire}=${e.modelId}@$price/${e.maxOutputTokens}/${e.timeoutMs}');
  }
  return 'cfg1-${_fnv1a(parts.join(';')).toRadixString(16).padLeft(8, '0')}';
}

int _fnv1a(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}
