import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';

/// Read side of the credit data: balance, ledger, daily usage and the Limits_Document.
abstract interface class CreditsRepository {
  /// Listener on the balance document. Attach it only while a screen shows the balance.
  Stream<Balance?> watchBalance(String workspaceId);

  /// [fromServer] forces a server read (used by the pre-flight check when online).
  Future<Balance?> balance(String workspaceId, {bool fromServer = false});

  /// Ledger entries of the member's own actions, newest first, in pages of at most 25.
  Future<Page<LedgerEntry>> ledger(String workspaceId, String actorId, {PageCursor? after, int? limit});

  Future<DailyUsage?> usage(String workspaceId, {required int day, required String uid, bool fromServer = false});

  Future<LimitsDocument?> limits({bool fromServer = false});
}
