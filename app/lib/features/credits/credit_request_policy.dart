// What the app offers for credit requests (Requirement 53). Pure Dart, no Flutter or Firebase imports.
import 'package:dwino_ai/core/data/models/enums.dart';

/// How the credit request entry looks wherever it appears.
enum CreditRequestEntry {
  /// Nothing to show: the workspace has credits and no request needs attention.
  hidden,

  /// The form can be opened and submitted.
  available,

  /// A request is waiting for a decision; its status is shown and no new one can be sent.
  pending,

  /// The last request was approved; shown while the workspace still has no credits left.
  approved,

  /// The last request was rejected with the operator's note; a new one can be sent.
  rejected,

  /// Locked until a parent or guardian consents (Requirement 53.11).
  blockedNeedsConsent,

  /// The `creditRequests` flag is off: shown as unavailable with an explanation (Requirement 53.12).
  unavailableFlag,

  /// Offline: the entry shows the status but submission is disabled (Requirement 53.13).
  offline,
}

class CreditRequestInputs {
  final int availableMicro;

  /// The status of the existing request, or null when none was submitted.
  final CreditRequestStatus? status;

  /// The user is below the Consent_Age and no parental consent is recorded.
  final bool needsParentalConsent;
  final bool flagOn;
  final bool online;

  /// The Workspace is the user's Personal_Workspace (only those take requests in Release 1).
  final bool personal;
  const CreditRequestInputs({
    required this.availableMicro,
    required this.status,
    required this.needsParentalConsent,
    required this.flagOn,
    required this.online,
    this.personal = true,
  });
}

abstract final class CreditRequestPolicy {
  /// The entry to show. First match wins: not personal, consent, flag, pending, offline, rejected, balance.
  static CreditRequestEntry entry(CreditRequestInputs i) {
    if (!i.personal) return CreditRequestEntry.hidden;
    final noCredits = i.availableMicro <= 0;
    if (i.needsParentalConsent) return noCredits ? CreditRequestEntry.blockedNeedsConsent : CreditRequestEntry.hidden;
    if (!i.flagOn) return noCredits ? CreditRequestEntry.unavailableFlag : CreditRequestEntry.hidden;
    // A pending request is shown everywhere the form is offered, even when credits arrived some other way.
    if (i.status == CreditRequestStatus.pending) return CreditRequestEntry.pending;
    if (!noCredits) return CreditRequestEntry.hidden;
    if (!i.online) return CreditRequestEntry.offline;
    return switch (i.status) {
      CreditRequestStatus.rejected => CreditRequestEntry.rejected,
      CreditRequestStatus.approved => CreditRequestEntry.approved,
      _ => CreditRequestEntry.available,
    };
  }

  /// Whether the form may be submitted now: one open request at a time, consent, flag and connectivity.
  static bool canSubmit(CreditRequestInputs i) =>
      i.personal && !i.needsParentalConsent && i.flagOn && i.online && i.status != CreditRequestStatus.pending;

  /// Whether to open the dialog after onboarding: once, with a zero balance and no request yet (Requirement 53.2).
  static bool offerAfterOnboarding(CreditRequestInputs i, {required bool alreadyShown}) =>
      !alreadyShown && i.status == null && entry(i) == CreditRequestEntry.available;

  /// Validation of the form fields; null when valid.
  static String? purposeError(String purpose) {
    final n = purpose.trim().length;
    if (n < 1) return 'empty';
    if (n > 500) return 'too_long';
    return null;
  }

  static String? organizationError(String organization) => organization.trim().length > 120 ? 'too_long' : null;
}
