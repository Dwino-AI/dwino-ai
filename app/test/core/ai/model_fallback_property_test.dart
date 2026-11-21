import 'package:dwino_ai/core/ai/model_selection.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// The rule of Property 59, written independently of [selectModel].
bool _usable(ModelRole role, ModelsConfig m, PricingConfig p, Map<ModelRole, int> failures, Set<ModelRole> notFound) {
  final e = m.roles[role];
  return e != null &&
      e.enabled &&
      p.models.containsKey(e.modelId) &&
      !notFound.contains(role) &&
      (failures[role] ?? 0) < 3;
}

void main() {
  final roles = ModelRole.values;
  // Per role: enabled, priced, failure count, not found, fallback (index into roles or none).
  final roleSpec = combine4(
    boolean(),
    boolean(),
    integer(min: 0, max: 5),
    combine2(boolean(), integer(min: -1, max: roles.length - 1)),
  );
  final registry = list(roleSpec, minLength: roles.length, maxLength: roles.length);

  // Feature: dwino-ai-platform, Property 59: Model fallback selection
  property('Feature: dwino-ai-platform, Property 59: Model fallback selection', () {
    forAll(combine2(registry, constantFrom(roles)), (v) {
      final (specs, requested) = v;
      final entries = <ModelRole, ModelEntry>{};
      final prices = <String, ModelPrice>{};
      final failures = <ModelRole, int>{};
      final notFound = <ModelRole>{};
      for (var i = 0; i < roles.length; i++) {
        final (enabled, priced, fails, (missing, fallback)) = specs[i];
        final id = 'm$i';
        // Remote_Config rejects fallback cycles; keep the graph acyclic by pointing only to later roles.
        final to = fallback > i ? roles[fallback] : null;
        entries[roles[i]] = ModelEntry(
          modelId: id,
          enabled: enabled,
          maxOutputTokens: 1,
          timeoutMs: 1,
          fallbackRole: to,
          inputModalities: const {Modality.text},
          streaming: false,
        );
        if (priced) prices[id] = ModelPrice(priceVersion: 'p', effectiveFrom: DateTime.utc(2026), rates: const {});
        if (fails > 0) failures[roles[i]] = fails;
        if (missing) notFound.add(roles[i]);
      }
      final models = ModelsConfig(roles: entries);
      final pricing = PricingConfig(
        models: prices,
        tokenRatios: const TokenRatios(
          videoTokensPerSecond: 1,
          audioTokensPerSecond: 1,
          imageTokensPerTile: 1,
          charactersPerToken: 1,
        ),
      );
      final selection = selectModel(requested, models, pricing, failures: failures, notFound: notFound);

      // Walk the fallback chain by the rule and compare.
      ModelRole? expected;
      ModelRole? r = requested;
      final seen = <ModelRole>{};
      while (r != null && seen.add(r)) {
        if (_usable(r, models, pricing, failures, notFound)) {
          expected = r;
          break;
        }
        r = entries[r]?.fallbackRole;
      }
      expect(selection?.served, expected);
      if (selection != null) {
        // The role's own model is used whenever it is usable.
        if (_usable(requested, models, pricing, failures, notFound)) expect(selection.served, requested);
        // The served entry is the registry entry of the served role, so it is the model billed.
        expect(selection.entry.modelId, entries[selection.served]!.modelId);
        expect(pricing.models.containsKey(selection.entry.modelId), isTrue);
        expect(selection.isFallback, selection.served != requested);
        expect(selection.skipped.map((s) => s.$1), isNot(contains(selection.served)));
      }
    });
  });
}
