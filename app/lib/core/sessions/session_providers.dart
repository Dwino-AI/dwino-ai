import 'dart:async';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/device_id.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/sessions/session_config.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/sessions/session_deletion.dart';
import 'package:dwino_ai/core/sessions/session_list_logic.dart';
import 'package:dwino_ai/core/sessions/workspace_resolution.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/sessions/session_providers.g.dart';

@Riverpod(keepAlive: true)
SessionDeletionService? sessionDeletionService(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return null;
  return SessionDeletionService(
    ref.watch(sessionRepositoryProvider),
    PendingDeletionStore(ref.watch(sharedPreferencesProvider), uid),
  );
}

/// Finishes interrupted deletions once per signed-in user, at start and before any list is shown. Watched by the
/// app root.
@Riverpod(keepAlive: true)
Future<void> sessionDeletionResume(Ref ref) async {
  await ref.watch(sessionDeletionServiceProvider)?.resumePending();
}

class SessionListState {
  final List<SessionItem> items;
  final PageCursor? next;
  final bool loadingMore;
  final bool loadMoreFailed;

  /// Events deleted so far, per session being deleted.
  final Map<String, int> deleting;

  const SessionListState({
    this.items = const [],
    this.next,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.deleting = const {},
  });

  bool get hasMore => next != null;

  SessionListState copyWith({
    List<SessionItem>? items,
    PageCursor? next,
    bool clearNext = false,
    bool? loadingMore,
    bool? loadMoreFailed,
    Map<String, int>? deleting,
  }) => SessionListState(
    items: items ?? this.items,
    next: clearNext ? null : (next ?? this.next),
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    deleting: deleting ?? this.deleting,
  );
}

/// The Student's sessions in one Workspace, newest update first, 25 per page. Auto-disposed with the screen.
@riverpod
class SessionList extends _$SessionList {
  @override
  Future<SessionListState> build(String workspaceId) async {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const SessionListState();
    await ref.watch(sessionDeletionResumeProvider.future);
    final page = await ref.watch(sessionRepositoryProvider).list(workspaceId, uid, limit: kDefaultPageSize);
    return SessionListState(items: _items(page), next: page.next);
  }

  List<SessionItem> _items(Page<Versioned<TutorSession>> page) => mergeSessionPage(const [], [
    for (final v in page.items)
      ?SessionItem.from(v),
  ]);

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> loadMore() async {
    final current = state.value;
    final uid = ref.read(currentUidProvider);
    if (current == null || uid == null || current.next == null || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true, loadMoreFailed: false));
    try {
      final page = await ref
          .read(sessionRepositoryProvider)
          .list(workspaceId, uid, after: current.next, limit: kDefaultPageSize);
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(
          items: mergeSessionPage(latest.items, _items(page)),
          next: page.next,
          clearNext: page.next == null,
          loadingMore: false,
        ),
      );
    } catch (_) {
      state = AsyncData((state.value ?? current).copyWith(loadingMore: false, loadMoreFailed: true));
    }
  }

  /// Optimistic: the row changes at once and goes back when the write fails. Returns false on failure.
  Future<bool> rename(String sessionId, String title) async {
    final clean = validSessionTitle(title);
    final current = state.value;
    if (clean == null || current == null) return false;
    List<SessionItem> withTitle(String Function(SessionItem) pick) => [
      for (final s in current.items) s.id == sessionId ? s.copyWith(title: pick(s)) : s,
    ];
    final before = {for (final s in current.items) s.id: s.title};
    state = AsyncData(current.copyWith(items: withTitle((_) => clean)));
    try {
      await ref.read(sessionRepositoryProvider).rename(sessionId, clean);
      return true;
    } catch (_) {
      final now = state.value;
      if (now != null) {
        state = AsyncData(
          now.copyWith(items: [for (final s in now.items) s.id == sessionId ? s.copyWith(title: before[s.id]) : s]),
        );
      }
      return false;
    }
  }

  /// Deletes the session and its events with progress. Returns false when it was interrupted; it resumes at the
  /// next start.
  Future<bool> delete(String sessionId) async {
    final service = ref.read(sessionDeletionServiceProvider);
    final current = state.value;
    if (service == null || current == null || current.deleting.containsKey(sessionId)) return false;
    state = AsyncData(current.copyWith(deleting: {...current.deleting, sessionId: 0}));
    try {
      await service.delete(
        sessionId,
        onProgress: (n) {
          final s = state.value;
          if (s != null) state = AsyncData(s.copyWith(deleting: {...s.deleting, sessionId: n}));
        },
      );
      final s = state.value;
      if (s != null) {
        state = AsyncData(
          s.copyWith(
            items: [for (final i in s.items) if (i.id != sessionId) i],
            deleting: {...s.deleting}..remove(sessionId),
          ),
        );
      }
      return true;
    } catch (_) {
      final s = state.value;
      if (s != null) state = AsyncData(s.copyWith(deleting: {...s.deleting}..remove(sessionId)));
      return false;
    }
  }
}

/// Creates a session in the Active_Workspace and returns its id (Requirement 18.2). Kept alive so a creation that
/// outlives the button (navigation, rebuild) still completes.
@Riverpod(keepAlive: true)
class SessionStarter extends _$SessionStarter {
  @override
  bool build() => false; // true while a session is being created

  /// Null when a session cannot start here or creation failed.
  Future<String?> start(String workspaceId, {required String title}) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || state) return null;
    final type = workspaceId == Workspace.personalId(uid) ? WorkspaceType.personal : WorkspaceType.teacher;
    // A Teacher_Workspace session needs an assignment (Phase 2b); Release 1 starts only in the Personal_Workspace.
    if (!canStartSession(type: type, hasAssignmentForStudent: false)) return null;
    state = true;
    try {
      final models = ref.read(modelsConfigProvider);
      final pricing = ref.read(pricingConfigProvider);
      return await ref
          .read(sessionRepositoryProvider)
          .create(
            workspaceId: workspaceId,
            ownerId: uid,
            title: title,
            deviceId: ref.read(deviceIdProvider),
            models: resolveSessionModels(models, pricing),
            configVersion: sessionConfigVersion(models, pricing),
          );
    } catch (_) {
      return null;
    } finally {
      state = false;
    }
  }
}

/// The summary of a session, or null when it has none yet. Read from the Firestore cache first, so it works offline.
@riverpod
Future<SessionSummary?> pastSummary(Ref ref, String sessionId) => ref.watch(summaryRepositoryProvider).get(sessionId);
