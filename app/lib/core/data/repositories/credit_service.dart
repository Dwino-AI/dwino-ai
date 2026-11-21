import 'package:dwino_ai/core/data/models/enums.dart';

/// Result of the pre-flight check that runs before every cloud AI request.
sealed class PreflightResult {
  const PreflightResult();
}

final class PreflightOk extends PreflightResult {
  final int availableMicro;
  const PreflightOk(this.availableMicro);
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

/// Everything a settlement needs. The client implementation uses [costMicro]; the server implementation
/// recomputes the cost from [usage] and ignores it.
class SettlementRequest {
  final String requestId;
  final String workspaceId;
  final String actorId;
  final String? sessionId;
  final LedgerReason reason;
  final String modelId;
  final String priceVersion;

  /// Token counts by modality, as reported by the model.
  final Map<String, int> usage;

  /// Cost computed from [usage] and the price captured with the request.
  final int costMicro;

  /// The maximum cost estimated before the call.
  final int maxCostMicro;

  /// Allowed overrun above [maxCostMicro], in percent.
  final int overrunCapPct;

  const SettlementRequest({
    required this.requestId,
    required this.workspaceId,
    required this.actorId,
    this.sessionId,
    required this.reason,
    required this.modelId,
    required this.priceVersion,
    required this.usage,
    required this.costMicro,
    required this.maxCostMicro,
    this.overrunCapPct = 25,
  });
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
  Future<PreflightResult> preflight({
    required String workspaceId,
    required String actorId,
    required int maxCostMicro,
  });

  /// Idempotent per [SettlementRequest.requestId].
  Future<SettlementResult> settle(SettlementRequest request);
}
