// Pure logic of the credit screens (Requirements 10.12 to 10.14, 13). No Flutter or Firebase imports.
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';

/// The balance state the screens show.
enum BalanceState { ok, low, exhausted }

BalanceState balanceState(int availableMicro, int lowBalanceMicro) {
  if (availableMicro <= 0) return BalanceState.exhausted;
  if (availableMicro <= lowBalanceMicro) return BalanceState.low;
  return BalanceState.ok;
}

/// Whether a pending turn refused for lack of credits can now be sent (Requirement 13.4).
bool canSendPending({required int availableMicro, required int requiredMicro}) => availableMicro >= requiredMicro;

/// Start of the local calendar day of [t].
DateTime startOfDay(DateTime t) => DateTime(t.year, t.month, t.day);

/// Start of the local week (Monday) of [t].
DateTime startOfWeek(DateTime t) => startOfDay(t).subtract(Duration(days: t.weekday - DateTime.monday));

DateTime startOfMonth(DateTime t) => DateTime(t.year, t.month);

/// Debited micro-credits of one period, split by reason and by session.
class SpendingPeriod {
  final int totalMicro;
  final Map<LedgerReason, int> byReason;

  /// Keyed by session id; calls outside a session are under the empty key.
  final Map<String, int> bySession;
  const SpendingPeriod({this.totalMicro = 0, this.byReason = const {}, this.bySession = const {}});
}

class SpendingSummary {
  final SpendingPeriod today;
  final SpendingPeriod week;
  final SpendingPeriod month;
  const SpendingSummary({required this.today, required this.week, required this.month});
}

/// The spending summary of the current day, week and month in local time (Requirement 13.9). Only debits count;
/// grants are not spending. Entries without a server time yet count as now.
SpendingSummary spendingSummary(Iterable<LedgerEntry> entries, DateTime now) {
  SpendingPeriod period(DateTime from) {
    var total = 0;
    final reasons = <LedgerReason, int>{};
    final sessions = <String, int>{};
    for (final e in entries) {
      if (e.amountMicro >= 0) continue;
      final at = (e.createdAt ?? now).toLocal();
      if (at.isBefore(from)) continue;
      final amount = -e.amountMicro;
      total += amount;
      final parts = e.parts;
      if (parts == null || parts.isEmpty) {
        reasons[e.reason] = (reasons[e.reason] ?? 0) + amount;
      } else {
        // A settled turn counts under the reason of each of its calls (Requirement 13.9). Rounding left over by the
        // split goes to the entry's own reason, so the parts always add up to the debit.
        var assigned = 0;
        for (final part in parts) {
          reasons[part.reason] = (reasons[part.reason] ?? 0) + part.amountMicro;
          assigned += part.amountMicro;
        }
        if (assigned != amount) reasons[e.reason] = (reasons[e.reason] ?? 0) + (amount - assigned);
      }
      sessions[e.sessionId ?? ''] = (sessions[e.sessionId ?? ''] ?? 0) + amount;
    }
    return SpendingPeriod(totalMicro: total, byReason: reasons, bySession: sessions);
  }

  final local = now.toLocal();
  return SpendingSummary(
    today: period(startOfDay(local)),
    week: period(startOfWeek(local)),
    month: period(startOfMonth(local)),
  );
}

/// One day of the ledger list.
class LedgerDay {
  final DateTime day;
  final List<LedgerEntry> entries;

  /// Net change of the day (grants positive, debits negative).
  final int netMicro;
  const LedgerDay(this.day, this.entries, this.netMicro);
}

/// Groups entries (newest first) by local day, keeping the order (Requirement 10.14).
List<LedgerDay> groupByDay(Iterable<LedgerEntry> entries, DateTime now) {
  final days = <LedgerDay>[];
  for (final e in entries) {
    final day = startOfDay((e.createdAt ?? now).toLocal());
    if (days.isNotEmpty && days.last.day == day) {
      final last = days.removeLast();
      days.add(LedgerDay(day, [...last.entries, e], last.netMicro + e.amountMicro));
    } else {
      days.add(LedgerDay(day, [e], e.amountMicro));
    }
  }
  return days;
}
