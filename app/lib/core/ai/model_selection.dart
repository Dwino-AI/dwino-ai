import 'package:dwino_ai/core/remote_config/config_types.dart';

/// Consecutive server or rate-limit failures after which a role switches to its fallback (Requirement 31.6).
const int kFailuresBeforeFallback = 3;

/// Why a role did not use its own model.
enum FallbackReason { disabled, notPriced, notFound, failures }

/// The model chosen for a role: the served role and its entry, and the path taken to get there.
class ModelSelection {
  final ModelRole requested;
  final ModelRole served;
  final ModelEntry entry;

  /// Why each skipped role was skipped, in order. Empty when the role's own model is used.
  final List<(ModelRole, FallbackReason)> skipped;
  const ModelSelection({required this.requested, required this.served, required this.entry, this.skipped = const []});
  bool get isFallback => served != requested;
}

/// Property 59. A role uses its own model while the model is enabled, has a price and has failed fewer than
/// [kFailuresBeforeFallback] times in a row (and was not reported missing); otherwise its fallback role, judged
/// the same way; otherwise nothing (unavailable). Pure.
ModelSelection? selectModel(
  ModelRole role,
  ModelsConfig models,
  PricingConfig pricing, {
  Map<ModelRole, int> failures = const {},
  Set<ModelRole> notFound = const {},
}) {
  final skipped = <(ModelRole, FallbackReason)>[];
  final visited = <ModelRole>{};
  ModelRole? current = role;
  while (current != null && visited.add(current)) {
    final entry = models.roles[current];
    if (entry != null) {
      final reason = !entry.enabled
          ? FallbackReason.disabled
          : !pricing.models.containsKey(entry.modelId)
          ? FallbackReason.notPriced
          : notFound.contains(current)
          ? FallbackReason.notFound
          : (failures[current] ?? 0) >= kFailuresBeforeFallback
          ? FallbackReason.failures
          : null;
      if (reason == null) return ModelSelection(requested: role, served: current, entry: entry, skipped: skipped);
      skipped.add((current, reason));
      current = entry.fallbackRole;
    } else {
      current = null;
    }
  }
  return null;
}
