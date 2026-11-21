// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dwino_ai/core/credits/credit_markers.dart';
import 'package:dwino_ai/core/credits/pending_calls.dart';
import 'package:dwino_ai/core/credits/settlement_plan.dart';
import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/refs/firestore_refs.dart';
import 'package:dwino_ai/core/data/repositories/credit_service.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/utils/backoff.dart';
import 'package:dwino_ai/core/utils/server_clock.dart';

/// Firestore errors that a retry can fix. Anything else (for example a rules rejection) will not change.
bool isTransientFirestoreError(Object error) {
  if (error is! FirebaseException) return false;
  return const {
    'unavailable',
    'deadline-exceeded',
    'network-request-failed',
    'aborted',
    'cancelled',
    'resource-exhausted',
    'unknown',
  }.contains(error.code);
}

/// A settlement report older than this blocks new cloud requests (Requirement 52.8).
const Duration kUnsettledBlockAfter = Duration(minutes: 5);

/// The public-beta credit accounting (Requirement 52): the client debits credits itself inside Firestore
/// transactions that the Security_Rules constrain.
class ClientCreditService implements CreditService, CreditMarkers {
  final FirestoreRefs _refs;
  final ServerClock _clock;
  final PendingCallStore _pending;
  final int Function() _confirmThresholdMicro;
  final DateTime Function() _deviceNow;
  final Backoff _backoff;
  final Future<void> Function(Duration) _sleep;

  /// At most 2 cloud requests run at once; the gateway acquires a slot before each call.
  @override
  final InFlightLimiter inFlight;
  Future<void>? _draining;

  ClientCreditService({
    required FirestoreRefs refs,
    required ServerClock clock,
    required PendingCallStore pending,
    required int Function() confirmThresholdMicro,
    InFlightLimiter? inFlight,
    DateTime Function()? deviceNow,
    Backoff backoff = Backoff.background,
    Future<void> Function(Duration)? sleep,
  }) : _refs = refs,
       _clock = clock,
       _pending = pending,
       _confirmThresholdMicro = confirmThresholdMicro,
       _deviceNow = deviceNow ?? DateTime.now,
       _backoff = backoff,
       _sleep = sleep ?? Future<void>.delayed,
       inFlight = inFlight ?? InFlightLimiter();

  // ---- pre-flight ----

  @override
  Future<PreflightResult> preflight({
    required String workspaceId,
    required String actorId,
    required int maxCostMicro,
  }) async {
    final oldest = await oldestUnsettled();
    if (oldest != null && _deviceNow().difference(oldest) > kUnsettledBlockAfter) return const PreflightUnsettled();
    final now = _clock.now();
    final day = utcDay(now);
    try {
      // Server reads: the balance and the counters decide, not a cached copy.
      final results = await Future.wait([
        _refs.balance(workspaceId).doc('current').get(const GetOptions(source: Source.server)),
        _refs.usage(workspaceId).doc(DailyUsage.idFor(day, actorId)).get(const GetOptions(source: Source.server)),
        _refs.limits.get(const GetOptions(source: Source.server)),
      ]);
      final balance = (results[0] as DocumentSnapshot<Balance>).data();
      final usage = (results[1] as DocumentSnapshot<DailyUsage>).data();
      final limits = (results[2] as DocumentSnapshot<LimitsDocument>).data();
      if (limits == null) return const PreflightNotConfigured();
      if ((usage?.requests ?? 0) >= limits.dailyRequests || (usage?.spentMicro ?? 0) >= limits.dailySpendMicro) {
        return PreflightDailyCap(nextUtcMidnight(now));
      }
      final available = balance?.availableMicro ?? 0;
      if (available < maxCostMicro) {
        return PreflightInsufficientCredits(requiredMicro: maxCostMicro, availableMicro: available);
      }
      return PreflightOk(
        available,
        maxCostMicro: maxCostMicro,
        needsConfirmation: maxCostMicro > _confirmThresholdMicro(),
      );
    } on FirebaseException catch (e) {
      if (isTransientFirestoreError(e)) return const PreflightOffline();
      rethrow;
    }
  }

  // ---- settlement ----

  /// The Client_Settlement: one transaction that is idempotent per request id.
  @override
  Future<SettlementResult> settle(SettlementRequest request) {
    final entryId = LedgerEntry.idFor(request.requestId, LedgerEntryType.settle);
    final ws = request.workspaceId;
    final day = utcDay(_clock.now());
    final usageId = DailyUsage.idFor(day, request.actorId);
    return _refs.db.runTransaction<SettlementResult>((tx) async {
      // All reads first (Firestore requires it), the existing entry before anything else (idempotency).
      final existing = (await tx.get(_refs.ledger(ws).doc(entryId))).data();
      if (existing != null) {
        return SettlementResult(
          chargedMicro: -existing.amountMicro,
          shortfallMicro: existing.shortfallMicro ?? 0,
          balanceAfterMicro: existing.balanceAfterMicro,
          alreadySettled: true,
        );
      }
      final balanceRef = _refs.balance(ws).doc('current');
      final balance = (await tx.get(balanceRef)).data()?.availableMicro ?? 0;
      final usageRef = _refs.usage(ws).doc(usageId);
      final usage = (await tx.get(usageRef)).data();
      final limits = (await tx.get(_refs.limits)).data();
      if (limits == null) throw FirebaseException(plugin: 'cloud_firestore', code: 'failed-precondition');
      final plan = planSettlement(
        costMicro: request.costMicro,
        maxCostMicro: request.maxCostMicro,
        overrunCapPct: request.overrunCapPct,
        balanceMicro: balance,
        limits: SettlementLimits(
          maxEntryMicro: limits.maxEntryMicro,
          dailyRequests: limits.dailyRequests,
          dailySpendMicro: limits.dailySpendMicro,
        ),
        requestsToday: usage?.requests ?? 0,
        spentToday: usage?.spentMicro ?? 0,
      );
      // A debit of zero writes nothing: the rules need a negative ledger amount, and nothing was charged.
      if (!plan.writes) {
        return SettlementResult(chargedMicro: 0, shortfallMicro: plan.shortfall, balanceAfterMicro: balance);
      }
      tx.set(
        _refs.ledger(ws).doc(entryId),
        LedgerEntry(
          id: entryId,
          type: LedgerEntryType.settle,
          amountMicro: -plan.charged,
          balanceAfterMicro: plan.balanceAfter,
          reason: request.reason,
          requestId: request.requestId,
          actorId: request.actorId,
          modelId: request.modelId,
          priceVersion: request.priceVersion,
          usage: request.usage.isEmpty ? null : request.usage,
          sessionId: request.sessionId,
          shortfallMicro: plan.shortfall > 0 ? plan.shortfall : null,
        ),
      );
      tx.update(_refs.db.doc('workspaces/$ws/balance/current'), {
        'availableMicro': plan.balanceAfter,
        'lastEntryId': entryId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (plan.usageRequests != null) {
        final rawUsage = _refs.db.doc('workspaces/$ws/usage/$usageId');
        if (usage == null) {
          tx.set(rawUsage, {
            'uid': request.actorId,
            'day': day,
            'requests': plan.usageRequests,
            'spentMicro': plan.usageSpent,
            'expireAt': Timestamp.fromMillisecondsSinceEpoch(
              (day + 1) * Duration.millisecondsPerDay + const Duration(days: 90).inMilliseconds,
            ),
          });
        } else {
          tx.update(rawUsage, {'requests': plan.usageRequests, 'spentMicro': plan.usageSpent});
        }
      }
      return SettlementResult(
        chargedMicro: plan.charged,
        shortfallMicro: plan.shortfall,
        balanceAfterMicro: plan.balanceAfter,
      );
    });
  }

  // ---- markers, recovery and ordered replay ----

  /// Persists the marker before the model call (Requirement 52.7).
  @override
  Future<void> begin(PendingCall call) => _pending.put(call);

  /// Records the usage of a completed response in the marker, so a crash after delivery still settles.
  @override
  Future<void> reportUsage(String requestId, {required Map<String, int> usage, required int costMicro}) async {
    final call = (await _pending.all()).where((c) => c.requestId == requestId).firstOrNull;
    if (call == null) return;
    await _pending.put(call.withUsage(usage, costMicro));
  }

  /// A request that failed before any response charges nothing.
  @override
  Future<void> discard(String requestId) => _pending.remove(requestId);

  /// Settles the reported call [requestId] now. Returns null when the settlement could not reach the server: the
  /// report stays queued and [drain] retries it in order.
  @override
  Future<SettlementResult?> settlePending(String requestId) async {
    // An earlier report goes first, so settlements keep the order of the calls.
    final calls = [
      for (final c in await _pending.all())
        if (c.hasUsage) c,
    ];
    final index = calls.indexWhere((c) => c.requestId == requestId);
    if (index < 0) return null;
    for (var i = 0; i <= index; i++) {
      final result = await _settleOne(calls[i]);
      if (result == null) {
        unawaited(drain());
        return null;
      }
      if (i == index) return result;
    }
    return null;
  }

  /// One settlement attempt. Null on a transient failure; a rejection drops the report because retrying cannot help.
  Future<SettlementResult?> _settleOne(PendingCall call) async {
    try {
      final result = await settle(
        SettlementRequest(
          requestId: call.requestId,
          workspaceId: call.workspaceId,
          actorId: call.actorId,
          sessionId: call.sessionId,
          reason: call.reason,
          modelId: call.modelId,
          priceVersion: call.priceVersion,
          usage: call.usage ?? const {},
          costMicro: call.costMicro ?? 0,
          maxCostMicro: call.maxCostMicro,
          overrunCapPct: call.overrunCapPct,
        ),
      );
      await _pending.remove(call.requestId);
      return result;
    } on FirebaseException catch (e) {
      if (isTransientFirestoreError(e)) {
        AppLog.warning(LogCode.creditSettlementDeferred);
        return null;
      }
      AppLog.error(LogCode.creditSettlementRejected, error: e);
      await _pending.remove(call.requestId);
      return SettlementResult(chargedMicro: 0, shortfallMicro: call.costMicro ?? 0, balanceAfterMicro: 0);
    }
  }

  /// When the oldest unsettled report started, or null when none waits.
  Future<DateTime?> oldestUnsettled() async {
    final times = [
      for (final c in await _pending.all())
        if (c.hasUsage) c.startedAt,
    ];
    if (times.isEmpty) return null;
    return times.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// Settles every reported call in order, retrying with exponential backoff and jitter while the server cannot be
  /// reached. One drain runs at a time. Completes when the queue is empty.
  Future<void> drain({Random? random}) => _draining ??= _drain(random ?? Random()).whenComplete(() => _draining = null);

  Future<void> _drain(Random random) async {
    var attempt = 0;
    while (true) {
      final calls = [
        for (final c in await _pending.all())
          if (c.hasUsage) c,
      ];
      if (calls.isEmpty) return;
      var blocked = false;
      for (final call in calls) {
        if (await _settleOne(call) == null) {
          blocked = true;
          break; // Keep the order: nothing later settles before this one.
        }
        attempt = 0;
      }
      if (!blocked) continue;
      await _sleep(_backoff.delay(attempt++, random));
    }
  }

  /// At start: a marker without usage is discarded and charges nothing, a marker with usage is settled once
  /// (Requirement 52.7). Running it again never settles twice, because the ledger entry id is the idempotency key.
  @override
  Future<void> recover() async {
    for (final call in await _pending.all()) {
      if (!call.hasUsage) {
        await _pending.remove(call.requestId);
        AppLog.info(LogCode.creditMarkerRecovered, fields: {'settled': 0});
      }
    }
    await drain();
  }
}
