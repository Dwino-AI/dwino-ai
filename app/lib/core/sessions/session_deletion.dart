import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ids of sessions whose deletion started and has not finished, kept on the device so an interrupted deletion is
/// resumed at the next start (Requirement 18.8).
class PendingDeletionStore {
  final SharedPreferences _prefs;
  final String uid;
  PendingDeletionStore(this._prefs, this.uid);

  String get _key => 'sessions.pending_delete.$uid';

  Set<String> read() => (_prefs.getStringList(_key) ?? const <String>[]).toSet();

  Future<void> add(String id) => _prefs.setStringList(_key, (read()..add(id)).toList());

  Future<void> remove(String id) {
    final ids = read()..remove(id);
    return ids.isEmpty ? _prefs.remove(_key) : _prefs.setStringList(_key, ids.toList());
  }
}

/// Deletes sessions in batches (the repository does the batching) and remembers unfinished deletions.
class SessionDeletionService {
  final SessionRepository sessions;
  final PendingDeletionStore store;
  SessionDeletionService(this.sessions, this.store);

  /// Marks the session as being deleted, deletes its events and the session, then forgets the mark. When it throws,
  /// the mark stays so [resumePending] finishes the work later.
  Future<void> delete(String sessionId, {void Function(int deletedEvents)? onProgress}) async {
    await store.add(sessionId);
    await sessions.delete(sessionId, onProgress: onProgress);
    await store.remove(sessionId);
  }

  /// Finishes every deletion that was interrupted. Returns the ids that were completed; the others stay marked.
  Future<List<String>> resumePending() async {
    final done = <String>[];
    for (final id in store.read()) {
      try {
        await sessions.delete(id);
        await store.remove(id);
        done.add(id);
      } catch (_) {
        // Stays marked; the next start tries again.
      }
    }
    return done;
  }
}
