import 'package:dwino_ai/core/data/models/enums.dart';

/// Result of the local credit check that runs before every cloud AI call (Requirement 52.3).
sealed class PreflightResult {
  const PreflightResult();
}

final class PreflightOk extends PreflightResult {
  final int availableMicro;

  /// The maximum cost of the request that passed the check.
  final int maxCostMicro;

  /// The maximum cost is above the confirmation threshold, so the user has to confirm before the call.
  final bool needsConfirmation;
  const PreflightOk(this.availableMicro, {this.maxCostMicro = 0, this.needsConfirmation = false});
}

final class PreflightInsufficientCredits extends PreflightResult {
  final int requiredMicro;
  final int availableMicro;
  const PreflightInsufficientCredits({required this.requiredMicro, required this.availableMicro});
}

final class PreflightDailyCap extends PreflightResult {
  final DateTime resetAt;
  const PreflightDailyCap(this.resetAt);
}

/// There is no connection, so no cloud request starts (Requirement 52.8, 34).
final class PreflightOffline extends PreflightResult {
  const PreflightOffline();
}

/// A settlement report older than 5 minutes is still unsent, so no new cloud request starts (Requirement 52.8).
final class PreflightUnsettled extends PreflightResult {
  const PreflightUnsettled();
}

/// The Limits_Document does not exist yet (an operator has not seeded it), so settlements would be rejected.
final class PreflightNotConfigured extends PreflightResult {
  const PreflightNotConfigured();
}

/// One model call of a Turn_Bundle, as the settlement sees it.
class SettlementPart {
  final LedgerReason reason;
  final String modelId;
  final String priceVersion;

  /// Token counts by modality, as reported by the model.
  final Map<String, int> usage;

  /// Cost computed from [usage] and the price captured with the call.
  final int costMicro;

  /// The maximum cost estimated before the call.
  final int maxCostMicro;
  const SettlementPart({
    required this.reason,
    required this.modelId,
    required this.priceVersion,
    required this.usage,
    required this.costMicro,
    required this.maxCostMicro,
  });
}

/// Everything a settlement needs: one Turn_Bundle with one or more calls. The client implementation uses the part
/// costs; the server implementation recomputes them from the usage and ignores them.
class SettlementRequest {
  /// The bundle id; the ledger entry id derives from it.
  final String requestId;
  final String workspaceId;
  final String actorId;
  final String? sessionId;

  /// Allowed overrun above the total maximum cost, in percent.
  final int overrunCapPct;
  final List<SettlementPart> parts;
  const SettlementRequest({
    required this.requestId,
    required this.workspaceId,
    required this.actorId,
    this.sessionId,
    this.overrunCapPct = 25,
    required this.parts,
  });

  /// A bundle of one call.
  factory SettlementRequest.single({
    required String requestId,
    required String workspaceId,
    required String actorId,
    String? sessionId,
    required LedgerReason reason,
    required String modelId,
    required String priceVersion,
    required Map<String, int> usage,
    required int costMicro,
    required int maxCostMicro,
    int overrunCapPct = 25,
  }) => SettlementRequest(
    requestId: requestId,
    workspaceId: workspaceId,
    actorId: actorId,
    sessionId: sessionId,
    overrunCapPct: overrunCapPct,
    parts: [
      SettlementPart(
        reason: reason,
        modelId: modelId,
        priceVersion: priceVersion,
        usage: usage,
        costMicro: costMicro,
        maxCostMicro: maxCostMicro,
      ),
    ],
  );

  int get costMicro => parts.fold(0, (a, p) => a + p.costMicro);
  int get maxCostMicro => parts.fold(0, (a, p) => a + p.maxCostMicro);
  LedgerReason get reason => parts.first.reason;
}

class SettlementResult {
  /// The amount debited (zero for a repeated settlement of a free call).
  final int chargedMicro;
  final int shortfallMicro;
  final int balanceAfterMicro;

  /// True when this Request_Id had already been settled and nothing changed.
  final bool alreadySettled;

  const SettlementResult({
    required this.chargedMicro,
    required this.shortfallMicro,
    required this.balanceAfterMicro,
    this.alreadySettled = false,
  });
}

/// One interface for credit accounting. `ClientCreditService` is the public-beta implementation and
/// `ServerCreditService` (Phase S) replaces it behind the `serverCredits` flag without changing callers.
abstract interface class CreditService {
  Future<PreflightResult> preflight({required String workspaceId, required String actorId, required int maxCostMicro});

  /// Idempotent per [SettlementRequest.requestId].
  Future<SettlementResult> settle(SettlementRequest request);
}
