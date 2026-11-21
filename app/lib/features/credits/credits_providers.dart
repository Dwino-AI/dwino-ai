import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/credits/credit_view_logic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/features/credits/credits_providers.g.dart';

class LedgerListState {
  final List<LedgerEntry> entries;
  final PageCursor? next;
  final bool loading;
  final bool failed;

  /// False until the first page was requested.
  final bool started;
  const LedgerListState({
    this.entries = const [],
    this.next,
    this.loading = false,
    this.failed = false,
    this.started = false,
  });
  bool get hasMore => !started || next != null;
}

/// The member's own ledger entries of a Workspace, newest first, loaded in pages of 25 (Requirement 10.14).
@riverpod
class LedgerList extends _$LedgerList {
  @override
  LedgerListState build(String workspaceId) {
    Future.microtask(loadMore);
    return const LedgerListState();
  }

  Future<void> loadMore() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || state.loading || !state.hasMore) return;
    final current = state;
    state = LedgerListState(entries: current.entries, next: current.next, loading: true, started: true);
    try {
      final page = await ref
          .read(creditsRepositoryProvider)
          .ledger(workspaceId, uid, after: current.next, limit: kDefaultPageSize);
      if (!ref.mounted) return;
      state = LedgerListState(entries: [...current.entries, ...page.items], next: page.next, started: true);
    } catch (_) {
      if (!ref.mounted) return;
      // Keep the position so a retry asks for the same page again.
      state = LedgerListState(entries: current.entries, next: current.next, failed: true, started: current.started);
    }
  }
}

/// Spending of the current day, week and month (Requirement 13.9). Reads the member's entries back to the start of
/// the month or of the week, whichever is earlier, at most 20 pages.
@riverpod
Future<SpendingSummary> spending(Ref ref, String workspaceId) async {
  final uid = ref.watch(currentUidProvider);
  final now = DateTime.now();
  if (uid == null) return spendingSummary(const [], now);
  final from = [startOfMonth(now), startOfWeek(now)].reduce((a, b) => a.isBefore(b) ? a : b);
  final repo = ref.watch(creditsRepositoryProvider);
  final entries = <LedgerEntry>[];
  PageCursor? cursor;
  for (var i = 0; i < 20; i++) {
    final page = await repo.ledger(workspaceId, uid, after: cursor, limit: kMaxPageSize);
    entries.addAll(page.items);
    final oldest = page.items.lastOrNull?.createdAt;
    if (page.next == null || (oldest != null && oldest.toLocal().isBefore(from))) break;
    cursor = page.next;
  }
  return spendingSummary(entries, now);
}

/// The title of a session for the spending breakdown, from the cache first. Null when it is gone or unreadable.
@riverpod
Future<String?> sessionTitle(Ref ref, String sessionId) async {
  try {
    return (await ref.watch(sessionRepositoryProvider).get(sessionId))?.valueOrNull?.title;
  } catch (_) {
    return null;
  }
}
