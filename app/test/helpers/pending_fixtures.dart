import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/models/enums.dart';

/// A bundle of one call, as the tests of the credit service build it.
PendingCall singlePending({
  required String id,
  String workspaceId = 'p-u1',
  String actorId = 'u1',
  String? sessionId,
  LedgerReason reason = LedgerReason.tutorTurn,
  String modelId = 'm',
  String priceVersion = 'p1',
  int maxCostMicro = 2000000,
  DateTime? startedAt,
}) => PendingCall(
  requestId: id,
  workspaceId: workspaceId,
  actorId: actorId,
  sessionId: sessionId,
  startedAt: startedAt ?? DateTime.utc(2026),
  parts: [
    PendingPart(partId: '0', reason: reason, modelId: modelId, priceVersion: priceVersion, maxCostMicro: maxCostMicro),
  ],
);

extension PendingTestUsage on PendingCall {
  /// Records usage on every part (the tests use one part).
  PendingCall withUsage(Map<String, int> usage, int costMicro) =>
      withParts([for (final p in parts) p.withUsage(usage, costMicro)]);
}
