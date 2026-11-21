import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';

/// The crash-safety side of credit accounting that the AI gateway drives around each call (Requirement 52.7, 52.8).
/// `ClientCreditService` implements it for the public beta.
abstract interface class CreditMarkers {
  InFlightLimiter get inFlight;
  Future<void> begin(PendingCall call);
  Future<void> reportUsage(String requestId, {required Map<String, int> usage, required int costMicro});
  Future<void> discard(String requestId);

  /// Settles a reported call in order. Null when it could not reach the server; the report stays queued.
  Future<SettlementResult?> settlePending(String requestId);

  /// At start: discards markers without usage and settles the others.
  Future<void> recover();
}
