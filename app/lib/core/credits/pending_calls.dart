import 'dart:async';
import 'dart:convert';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One model call of a bundle that has started. Holds identifiers and numbers only.
class PendingPart {
  /// Unique within its bundle.
  final String partId;
  final LedgerReason reason;
  final String modelId;
  final String priceVersion;
  final int maxCostMicro;

  /// Set when the response completed. A part without usage charges nothing.
  final Map<String, int>? usage;
  final int? costMicro;
  const PendingPart({
    required this.partId,
    required this.reason,
    required this.modelId,
    required this.priceVersion,
    required this.maxCostMicro,
    this.usage,
    this.costMicro,
  });

  bool get hasUsage => usage != null && costMicro != null;

  /// What the part holds back from the balance while it waits: its cost once known, else its maximum.
  int get reservedMicro => hasUsage ? costMicro! : maxCostMicro;

  PendingPart withUsage(Map<String, int> usage, int costMicro) => PendingPart(
    partId: partId,
    reason: reason,
    modelId: modelId,
    priceVersion: priceVersion,
    maxCostMicro: maxCostMicro,
    usage: usage,
    costMicro: costMicro,
  );

  Map<String, Object?> toJson() => {
    'partId': partId,
    'reason': wireName(reason),
    'modelId': modelId,
    'priceVersion': priceVersion,
    'maxCostMicro': maxCostMicro,
    'usage': ?usage,
    'costMicro': ?costMicro,
  };

  static PendingPart fromJson(Map<String, Object?> m) => PendingPart(
    partId: m['partId']! as String,
    reason: LedgerReason.values.firstWhere((r) => wireName(r) == m['reason'], orElse: () => LedgerReason.unknown),
    modelId: m['modelId']! as String,
    priceVersion: m['priceVersion']! as String,
    maxCostMicro: m['maxCostMicro']! as int,
    usage: (m['usage'] as Map?)?.cast<String, int>(),
    costMicro: m['costMicro'] as int?,
  );
}

/// A Turn_Bundle that has started and is not settled yet: the marker of Requirement 52.7, and after the responses
/// the report that waits for its settlement. It holds identifiers and numbers only.
class PendingCall {
  /// The bundle id.
  final String requestId;
  final String workspaceId;
  final String actorId;
  final String? sessionId;
  final int overrunCapPct;
  final DateTime startedAt;
  final List<PendingPart> parts;
  const PendingCall({
    required this.requestId,
    required this.workspaceId,
    required this.actorId,
    this.sessionId,
    this.overrunCapPct = 25,
    required this.startedAt,
    required this.parts,
  });

  /// At least one call returned usage, so the bundle charges something. A bundle without any charges nothing.
  bool get hasUsage => parts.any((p) => p.hasUsage);

  /// The amount this bundle holds back from the balance until it settles.
  int get reservedMicro => parts.fold(0, (a, p) => a + p.reservedMicro);

  PendingCall withParts(List<PendingPart> parts) => PendingCall(
    requestId: requestId,
    workspaceId: workspaceId,
    actorId: actorId,
    sessionId: sessionId,
    overrunCapPct: overrunCapPct,
    startedAt: startedAt,
    parts: parts,
  );

  Map<String, Object?> toJson() => {
    'requestId': requestId,
    'workspaceId': workspaceId,
    'actorId': actorId,
    'sessionId': ?sessionId,
    'overrunCapPct': overrunCapPct,
    'startedAt': startedAt.millisecondsSinceEpoch,
    'parts': [for (final p in parts) p.toJson()],
  };

  static PendingCall? tryParse(Object? json) {
    try {
      final m = json as Map<String, Object?>;
      return PendingCall(
        requestId: m['requestId']! as String,
        workspaceId: m['workspaceId']! as String,
        actorId: m['actorId']! as String,
        sessionId: m['sessionId'] as String?,
        overrunCapPct: m['overrunCapPct']! as int,
        startedAt: DateTime.fromMillisecondsSinceEpoch(m['startedAt']! as int, isUtc: true),
        parts: [for (final p in m['parts']! as List) PendingPart.fromJson((p as Map).cast<String, Object?>())],
      );
    } on Object {
      return null; // A damaged entry is dropped: it can only mean an unsettled call, which charges nothing.
    }
  }
}

/// Persists [PendingCall]s so they survive a crash or restart. Entries keep their insertion order.
abstract interface class PendingCallStore {
  Future<List<PendingCall>> all();
  Future<void> put(PendingCall call);
  Future<void> remove(String requestId);
}

/// Stores the calls in the user-scoped preferences, so signing out removes them.
class PreferencesPendingCallStore implements PendingCallStore {
  static final String key = userScopedKey('credits.pending');
  final SharedPreferences _prefs;
  Future<void> _tail = Future.value();
  PreferencesPendingCallStore(this._prefs);

  List<PendingCall> _read() {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return [for (final j in jsonDecode(raw) as List) ?PendingCall.tryParse(j)];
    } on FormatException {
      return [];
    }
  }

  Future<void> _write(List<PendingCall> calls) =>
      calls.isEmpty ? _prefs.remove(key) : _prefs.setString(key, jsonEncode([for (final c in calls) c.toJson()]));

  // Writes run one after the other, so two calls that finish together never lose an update.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<List<PendingCall>> all() => _serial(() async => _read());

  @override
  Future<void> put(PendingCall call) => _serial(() async {
    final calls = _read();
    final i = calls.indexWhere((c) => c.requestId == call.requestId);
    if (i >= 0) {
      calls[i] = call;
    } else {
      calls.add(call);
    }
    await _write(calls);
  });

  @override
  Future<void> remove(String requestId) => _serial(() async {
    final calls = _read()..removeWhere((c) => c.requestId == requestId);
    await _write(calls);
  });
}

/// In memory, for tests and for platforms without preferences.
class MemoryPendingCallStore implements PendingCallStore {
  final List<PendingCall> _calls = [];
  @override
  Future<List<PendingCall>> all() async => List.of(_calls);
  @override
  Future<void> put(PendingCall call) async {
    final i = _calls.indexWhere((c) => c.requestId == call.requestId);
    i >= 0 ? _calls[i] = call : _calls.add(call);
  }

  @override
  Future<void> remove(String requestId) async => _calls.removeWhere((c) => c.requestId == requestId);
}

/// At most [max] cloud requests run at once per user (a Tutor turn and its background transcription), so parallel
/// requests cannot overspend by more than `max × maxCost` (Requirement 52).
class InFlightLimiter {
  final int max;
  int _active = 0;
  final _waiting = <Completer<void>>[];
  InFlightLimiter({this.max = 2});
  int get active => _active;
  bool tryAcquire() {
    if (_active >= max) return false;
    _active++;
    return true;
  }

  /// Waits for a free slot. Slots are handed out in arrival order.
  Future<void> acquire() {
    if (tryAcquire()) return Future.value();
    final waiter = Completer<void>();
    _waiting.add(waiter);
    return waiter.future;
  }

  void release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete(); // the slot passes to the next waiter
    } else if (_active > 0) {
      _active--;
    }
  }
}
