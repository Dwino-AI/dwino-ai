import 'package:dwino_ai/core/data/models/credit_models.dart';

/// Thrown when a submission is not allowed: a request is still pending, or the text is out of bounds.
class CreditRequestRejected implements Exception {
  final String reason;
  const CreditRequestRejected(this.reason);
}

/// The Credit_Request of a Workspace (Requirement 53). One document per Workspace.
abstract interface class CreditRequestRepository {
  /// Listener on the request of [workspaceId]; null when none was submitted. Attach it only while a screen shows it.
  Stream<CreditRequest?> watch(String workspaceId);

  Future<CreditRequest?> get(String workspaceId, {bool fromServer = false});

  /// Creates the first request (attempt 1), or, after a decision, replaces it with a clean pending one with the
  /// next attempt. Throws [CreditRequestRejected] while a request is pending.
  Future<CreditRequest> submit({
    required String workspaceId,
    required String requesterId,
    required String purpose,
    String? organization,
  });
}
