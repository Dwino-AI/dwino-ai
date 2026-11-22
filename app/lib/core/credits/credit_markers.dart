import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';

/// The crash-safety side of credit accounting that the AI gateway drives around each call (Requirement 52.7, 52.8).
/// `ClientCreditService` implements it for the public beta.
abstract interface class CreditMarkers {
  InFlightLimiter get inFlight;

  /// Persists a new bundle with its first part, before that part's model call. The bundle is open: the background
  /// replay leaves it alone until [settlePending] closes it.
  Future<void> begin(PendingCall call);

  /// Adds a part to an open bundle, before that part's model call.
  Future<void> addPart(String requestId, PendingPart part);

  /// Records the usage of a completed response on its part, so a crash after delivery still settles it.
  Future<void> reportUsage(String requestId, String partId, {required Map<String, int> usage, required int costMicro});

  /// A call failed before any response: its part is removed, and the bundle with it when no part is left.
  Future<void> discardPart(String requestId, String partId);

  /// Removes a bundle without charging.
  Future<void> discard(String requestId);

  /// Closes the bundle and settles it, in order after earlier reports. Null when it could not reach the server (the
  /// report stays queued) or when nothing was charged.
  Future<SettlementResult?> settlePending(String requestId);

  /// At start: discards markers without usage and settles the others.
  Future<void> recover();
}
