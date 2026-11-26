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

  // ---- local credit check ----

  /// Reads [ref] from the local cache; a document that is not cached is read once from the server. [server] forces
  /// the server (used to confirm a refusal).
  Future<DocumentSnapshot<T>> _read<T>(DocumentReference<T> ref, {bool server = false}) async {
    if (!server) {
      try {
        return await ref.get(const GetOptions(source: Source.cache));
      } on FirebaseException {
        // Not in the cache: fall through to one server read.
      }
    }
    return ref.get(const GetOptions(source: Source.server));
  }

  /// Decides from [balance], [usage] and [limits] whether a call of [maxCostMicro] may start, with [heldMicro] held
  /// back by calls that are not settled yet.
  PreflightResult _decide({
    required Balance? balance,
    required DailyUsage? usage,
    required LimitsDocument? limits,
    required int heldMicro,
    required int maxCostMicro,
    required DateTime now,
  }) {
    if (limits == null) return const PreflightNotConfigured();
    if ((usage?.requests ?? 0) >= limits.dailyRequests || (usage?.spentMicro ?? 0) >= limits.dailySpendMicro) {
      return PreflightDailyCap(nextUtcMidnight(now));
    }
    final available = (balance?.availableMicro ?? 0) - heldMicro;
    if (available < maxCostMicro) {
      return PreflightInsufficientCredits(requiredMicro: maxCostMicro, availableMicro: available < 0 ? 0 : available);
    }
    return PreflightOk(
      available,
      maxCostMicro: maxCostMicro,
      needsConfirmation: maxCostMicro > _confirmThresholdMicro(),
    );
  }

  /// The local credit check (Requirement 52.3). It reads the cache, not the server: the balance listener and this
  /// device's own settlements keep it current. Only a refusal is confirmed with one server read, because a cache
  /// that missed a grant would otherwise refuse a call that the balance covers.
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
    final held = [
      for (final c in await _pending.all())
        if (c.workspaceId == workspaceId) c.reservedMicro,
    ].fold<int>(0, (a, b) => a + b);
    try {
      Future<PreflightResult> check({required bool server}) async {
        final results = await Future.wait([
          _read(_refs.balance(workspaceId).doc('current'), server: server),
          _read(_refs.usage(workspaceId).doc(DailyUsage.idFor(day, actorId)), server: server),
          _read(_refs.limits, server: server),
        ]);
        return _decide(
          balance: (results[0] as DocumentSnapshot<Balance>).data(),
          usage: (results[1] as DocumentSnapshot<DailyUsage>).data(),
          limits: (results[2] as DocumentSnapshot<LimitsDocument>).data(),
          heldMicro: held,
          maxCostMicro: maxCostMicro,
          now: now,
        );
      }

      final local = await check(server: false);
      if (local is PreflightOk) return local;
      return await check(server: true);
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
      final shares = allocateCharge(plan.charged, [for (final p in request.parts) p.costMicro]);
      final mergedUsage = <String, int>{};
      for (final p in request.parts) {
        p.usage.forEach((k, v) => mergedUsage[k] = (mergedUsage[k] ?? 0) + v);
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
          modelId: request.parts.first.modelId,
          priceVersion: request.parts.first.priceVersion,
          usage: mergedUsage.isEmpty ? null : mergedUsage,
          parts: [
            for (var i = 0; i < request.parts.length; i++)
              if (shares[i] > 0)
                LedgerPart(reason: request.parts[i].reason, amountMicro: shares[i], modelId: request.parts[i].modelId),
          ],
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

  /// Bundles that are still collecting calls in this run. The background replay leaves them alone.
  final Set<String> _open = {};

  /// Persists the bundle and its first part before the model call (Requirement 52.7).
  @override
  Future<void> begin(PendingCall call) {
    _open.add(call.requestId);
    return _pending.put(call);
  }

  @override
  Future<void> addPart(String requestId, PendingPart part) async {
    final call = await _find(requestId);
    if (call == null) return;
    await _pending.put(call.withParts([...call.parts, part]));
  }

  Future<PendingCall?> _find(String requestId) async =>
      (await _pending.all()).where((c) => c.requestId == requestId).firstOrNull;

  /// Records the usage of a completed response on its part, so a crash after delivery still settles.
  @override
  Future<void> reportUsage(
    String requestId,
    String partId, {
    required Map<String, int> usage,
    required int costMicro,
  }) async {
    final call = await _find(requestId);
    if (call == null) return;
    await _pending.put(
      call.withParts([for (final p in call.parts) p.partId == partId ? p.withUsage(usage, costMicro) : p]),
    );
  }

  /// A call that failed before any response charges nothing and leaves no part.
  @override
  Future<void> discardPart(String requestId, String partId) async {
    final call = await _find(requestId);
    if (call == null) return;
    final rest = [
      for (final p in call.parts)
        if (p.partId != partId) p,
    ];
    if (rest.isEmpty) {
      _open.remove(requestId);
      await _pending.remove(requestId);
    } else {
      await _pending.put(call.withParts(rest));
    }
  }

  @override
  Future<void> discard(String requestId) {
    _open.remove(requestId);
    return _pending.remove(requestId);
  }

  /// Closes the bundle [requestId] and settles it now. Returns null when nothing was charged or when the settlement
  /// could not reach the server: the report stays queued and [drain] retries it in order.
  @override
  Future<SettlementResult?> settlePending(String requestId) async {
    _open.remove(requestId);
    final call = await _find(requestId);
    if (call == null) return null;
    if (!call.hasUsage) {
      await _pending.remove(requestId);
      return null;
    }
    // An earlier report goes first, so settlements keep the order of the bundles.
    final calls = [
      for (final c in await _pending.all())
        if (c.hasUsage && !_open.contains(c.requestId)) c,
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
          overrunCapPct: call.overrunCapPct,
          parts: [
            for (final p in call.parts)
              if (p.hasUsage)
                SettlementPart(
                  reason: p.reason,
                  modelId: p.modelId,
                  priceVersion: p.priceVersion,
                  usage: p.usage!,
                  costMicro: p.costMicro!,
                  maxCostMicro: p.maxCostMicro,
                ),
          ],
        ),
      );
      await _pending.remove(call.requestId);
      return result;
    } on FirebaseException catch (e, s) {
      if (isTransientFirestoreError(e)) {
        AppLog.warning(LogCode.creditSettlementDeferred, error: e, stackTrace: s);
        return null;
      }
      AppLog.error(LogCode.creditSettlementRejected, error: e, stackTrace: s);
      await _pending.remove(call.requestId);
      return SettlementResult(
        chargedMicro: 0,
        shortfallMicro: call.parts.fold(0, (a, p) => a + (p.costMicro ?? 0)),
        balanceAfterMicro: 0,
      );
    }
  }

  /// When the oldest unsettled report started, or null when none waits.
  Future<DateTime?> oldestUnsettled() async {
    final times = [
      for (final c in await _pending.all())
        if (c.hasUsage && !_open.contains(c.requestId)) c.startedAt,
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
          if (c.hasUsage && !_open.contains(c.requestId)) c,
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
