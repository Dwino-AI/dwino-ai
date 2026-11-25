// Incremental sync of the Retrieval_Index (design A9, Requirement 33, Property 39). Pure Dart.
import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/search/retrieval_index.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sync/sync_types.dart';
import 'package:dwino_ai/core/utils/backoff.dart';

/// Note key of the Workspaces the index was last synced for.
const String _membersKey = 'members';

/// Checkpoint key of the time the last full pass finished.
const String _syncedAtKey = 'syncedAt';

/// The largest page the sync reads when many documents share one `updatedAt` (see `_syncSource`).
const int kMaxSyncWidenedPage = 1600;

/// The longest an index may go without a full pass (a little less than the tombstone TTL of 30 days).
const Duration kMaxIndexAge = Duration(days: 28);

final DateTime _epoch = DateTime.fromMicrosecondsSinceEpoch(0, isUtc: true);

class IndexSyncEngine {
  final RetrievalIndex index;
  final RetrievalService service;
  final List<SyncSource> sources;
  final int pageSize;

  /// The Workspaces whose documents may be indexed (the user's Memberships), or null while they are not known. A
  /// document of another Workspace is never indexed (Property 40).
  final Set<String>? Function() allowedWorkspaces;

  final DateTime Function() _now;

  final List<StreamSubscription<List<SyncChange>>> _listeners = [];
  Future<void> _serial = Future.value();

  IndexSyncEngine({
    required this.index,
    required this.service,
    required this.sources,
    this.pageSize = kSyncPageSize,
    this.allowedWorkspaces = _anyWorkspace,
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  static Set<String>? _anyWorkspace() => null;

  /// Brings every source up to date. A page is applied document by document, and only after all of them are in the
  /// index does the checkpoint move (Requirement 33.5). A failure leaves the checkpoint where it was and rethrows.
  Future<void> syncAll() async {
    // Tombstones live 30 days. After a longer absence a deletion may have been purged before this device saw it, so
    // the index is rebuilt instead of trusted.
    final last = await index.checkpoint(_syncedAtKey);
    if (last != null && _now().difference(last) > kMaxIndexAge) await index.clearAll();
    for (final source in sources) {
      await _syncSource(source);
    }
    await index.setCheckpoint(_syncedAtKey, _now());
  }

  Future<void> _syncSource(SyncSource source) async {
    var limit = pageSize;
    while (true) {
      final checkpoint = await index.checkpoint(source.key) ?? _epoch;
      final page = await source.fetch(checkpoint, limit);
      if (page.isEmpty) return;
      final full = page.length >= limit;
      // A full page that is all one timestamp cannot be cut: the next query starts after that timestamp, so the
      // documents of the group beyond the page would be skipped for good. The page is read again, twice as large,
      // until the group ends. This only happens when `pageSize` or more documents share one `updatedAt`, which
      // one batch write can cause; the limit stops it at `kMaxSyncWidenedPage`.
      if (full && _singleTimestamp(page) && limit < kMaxSyncWidenedPage) {
        limit *= 2;
        continue;
      }
      for (final change in page) {
        await _apply(change);
      }
      final next = safeCheckpoint(page, full: full);
      if (next.isAfter(checkpoint)) await index.setCheckpoint(source.key, next);
      limit = pageSize;
      if (!full || !next.isAfter(checkpoint)) return;
    }
  }

  static bool _singleTimestamp(List<SyncChange> page) => page.every((c) => c.updatedAt == page.first.updatedAt);

  /// The timestamp up to which every document is in [page]. A full page may end in the middle of a group of
  /// documents with the same `updatedAt` (one batch has one timestamp), so the checkpoint stops before the last
  /// timestamp and the next page reads that group again (re-indexing an unchanged document is a no-op). When the
  /// whole page has one timestamp there is nothing earlier to use.
  static DateTime safeCheckpoint(List<SyncChange> page, {required bool full}) {
    final last = page.last.updatedAt;
    if (!full) return last;
    DateTime? earlier;
    for (final c in page) {
      if (c.updatedAt.isBefore(last) && (earlier == null || c.updatedAt.isAfter(earlier))) earlier = c.updatedAt;
    }
    return earlier ?? last;
  }

  Future<void> _apply(SyncChange change) async {
    for (final id in change.remove) {
      await service.remove(id);
    }
    final doc = change.upsert;
    if (doc == null) return;
    final allowed = allowedWorkspaces();
    if (allowed != null && !allowed.contains(doc.workspaceId)) {
      await service.remove(doc.docId);
      return;
    }
    await service.upsert(doc);
  }

  /// Foreground listeners on documents changed after each checkpoint. Call after [syncAll] succeeded. A listener
  /// error is reported to [onError], which should run the sync again with backoff.
  Future<void> attachListeners({required void Function(Object error) onError}) async {
    await detachListeners();
    for (final source in sources) {
      final checkpoint = await index.checkpoint(source.key) ?? _epoch;
      _listeners.add(
        source
            .watch(checkpoint)
            .listen(
              (changes) => _serial = _serial.then((_) => _applyLive(source, changes)).catchError(onError),
              onError: onError,
            ),
      );
    }
  }

  Future<void> _applyLive(SyncSource source, List<SyncChange> changes) async {
    if (changes.isEmpty) return;
    for (final change in changes) {
      await _apply(change);
    }
    final newest = changes.map((c) => c.updatedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final checkpoint = await index.checkpoint(source.key);
    if (checkpoint == null || newest.isAfter(checkpoint)) await index.setCheckpoint(source.key, newest);
  }

  Future<void> detachListeners() async {
    final listeners = List.of(_listeners);
    _listeners.clear();
    for (final l in listeners) {
      await l.cancel();
    }
  }

  /// The Memberships changed. Entries of a Workspace that is not in [workspaceIds] are removed (Requirement 46.7,
  /// Property 40). When a Workspace was added or entries were removed, the checkpoints are cleared, so a Workspace
  /// joined (or joined again) is indexed from its documents, which the sync skipped while it was not a Membership.
  /// Does nothing for an empty set, which means the Memberships are not known yet.
  Future<void> applyMemberships(Set<String> workspaceIds) async {
    if (workspaceIds.isEmpty) return;
    final previous = (await index.readNote(_membersKey))?.split(',').where((e) => e.isNotEmpty).toSet();
    final removed = await index.removeWorkspacesExcept(workspaceIds);
    final gained = previous != null && workspaceIds.any((w) => !previous.contains(w));
    if (removed > 0 || gained) await index.clearCheckpoints();
    final sorted = workspaceIds.toList()..sort();
    await index.writeNote(_membersKey, sorted.join(','));
  }
}

/// Runs the sync while the app is in the foreground and online, with retries (1 s × 2^k, jittered, capped at 5
/// minutes, Requirement 33.6). [start] and [stop] are idempotent.
class IndexSyncRunner {
  final IndexSyncEngine engine;
  final Backoff backoff;
  final Random _random;
  final Future<void> Function(Duration) _sleep;
  final void Function(Object error, StackTrace? stack)? onFailure;

  int _generation = 0;
  int _restarts = 0;
  bool _running = false;

  IndexSyncRunner({
    required this.engine,
    this.backoff = Backoff.background,
    Random? random,
    Future<void> Function(Duration)? sleep,
    this.onFailure,
  }) : _random = random ?? Random(),
       _sleep = sleep ?? Future<void>.delayed;

  bool get isRunning => _running;

  /// Starts syncing. Returns when the first successful pass finished and the listeners are attached, or when [stop]
  /// was called.
  Future<void> start() async {
    if (_running) return;
    _running = true;
    final generation = ++_generation;
    var attempt = 0;
    while (generation == _generation) {
      try {
        await engine.syncAll();
        if (generation != _generation) return;
        await engine.attachListeners(onError: (error) => _restart(generation, error));
        return;
      } catch (error, stack) {
        onFailure?.call(error, stack);
        await _sleep(backoff.delay(attempt++, _random));
      }
    }
  }

  void _restart(int generation, Object error) {
    if (generation != _generation) return;
    onFailure?.call(error, null);
    _running = false;
    unawaited(() async {
      await engine.detachListeners();
      await _sleep(backoff.delay(_restarts++, _random));
      if (generation == _generation) await start();
    }());
  }

  Future<void> stop() async {
    _generation++;
    _restarts = 0;
    _running = false;
    await engine.detachListeners();
  }
}
