import 'dart:async';

import 'package:dwino_ai/core/capability/capability_providers.dart';
import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:dwino_ai/core/data/models/workspace_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/sqlite_retrieval_index.dart';
import 'package:dwino_ai/core/search/sync/index_sync_engine.dart';
import 'package:dwino_ai/core/search/sync/sync_sources.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/services/sign_out_hooks_provider.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/search/index_sync_providers.g.dart';

/// The sync engine of the signed-in user, or null while signed out. The Memberships limit what may be indexed
/// (Property 40).
@Riverpod(keepAlive: true)
Future<IndexSyncEngine?> indexSyncEngine(Ref ref) async {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return null;
  final index = await ref.watch(retrievalIndexProvider.future);
  final service = await ref.watch(retrievalServiceProvider.future);
  if (index == null || service == null) return null;
  return IndexSyncEngine(
    index: index,
    service: service,
    sources: userSyncSources(uid, ref.watch(indexSourceRepositoryProvider)),
    allowedWorkspaces: () {
      final ids = {for (final m in ref.read(membershipsProvider).value ?? const <Membership>[]) m.workspaceId};
      return ids.isEmpty ? null : ids;
    },
  );
}

/// Keeps the Retrieval_Index current for the app lifetime (Requirement 33). Everything starts after the first frame,
/// only for a user who finished onboarding, only in the foreground and while online:
/// - an incremental sync, then listeners on changes after the checkpoint, with retries and backoff;
/// - removal of the entries of a Workspace whose Membership ended;
/// - the vectors of existing chunks, filled in the background when the embedding model arrives or changes;
/// - the embedder Self_Test, run again when the embedding model finishes downloading;
/// - destruction of the index at sign-out and account deletion.
@Riverpod(keepAlive: true)
void indexSyncStartup(Ref ref) {
  var started = false;
  var foreground = true;
  var refilling = false;
  String? lastUid;
  IndexSyncRunner? runner;
  Future<void> destroyOnSignOut() async {
    final uid = lastUid;
    lastUid = null;
    await runner?.stop();
    runner = null;
    if (uid != null) await SqliteRetrievalIndex.destroyNamed(uid);
  }

  final unregister = ref.read(signOutHooksProvider).register(destroyOnSignOut);
  ref.onDispose(unregister);

  Future<void> refill() async {
    if (refilling || !started) return;
    refilling = true;
    try {
      final service = await ref.read(retrievalServiceProvider.future);
      await service?.fillMissingVectors(shouldStop: () => !foreground);
    } catch (error, stack) {
      AppLog.error(LogCode.indexRefillFailed, error: error, stackTrace: stack);
    } finally {
      refilling = false;
    }
  }

  Future<void> reconcile() async {
    final uid = ref.read(currentUidProvider);
    final onboarded = ref.read(currentProfileProvider).value?.valueOrNull?.onboardingComplete ?? false;
    final online = ref.read(onlineProvider).value ?? true;
    final shouldRun = started && uid != null && onboarded && foreground && online;
    if (uid != null) lastUid = uid;
    if (!shouldRun) {
      await runner?.stop();
      return;
    }
    final engine = await ref.read(indexSyncEngineProvider.future);
    if (engine == null) return;
    final current = runner;
    if (current == null || !identical(current.engine, engine)) {
      await current?.stop();
      runner = IndexSyncRunner(
        engine: engine,
        onFailure: (error, stack) => AppLog.error(LogCode.indexSyncFailed, error: error, stackTrace: stack),
      );
    }
    final active = runner!;
    if (!active.isRunning) {
      await active.start();
      unawaited(refill());
    }
  }

  ref.listen(currentUidProvider, (_, _) => unawaited(reconcile()));
  ref.listen(currentProfileProvider.select((p) => p.value?.valueOrNull?.onboardingComplete), (_, _) {
    unawaited(reconcile());
  });
  ref.listen(onlineProvider, (_, _) => unawaited(reconcile()));

  ref.listen(membershipsProvider, (_, next) async {
    if (!started) return;
    final ids = {for (final m in next.value ?? const <Membership>[]) m.workspaceId};
    final engine = await ref.read(indexSyncEngineProvider.future);
    await engine?.applyMemberships(ids);
  });

  // Vectors are filled in when semantic search becomes possible (opt-in, verified embedder, model installed).
  ref.listen(featureUsableProvider(Feature.retrieval), (_, usable) {
    if (usable) unawaited(refill());
  });
  ref.listen(devicePreferencesControllerProvider.select((p) => p.semanticSearch), (_, on) {
    if (on) unawaited(refill());
  });
  // The Self_Test needs the model: run it when the download completes.
  ref.listen(modelPackStateProvider.select((s) => s[kEmbeddingModelFileId]?.status), (previous, status) {
    if (status == FileStatus.ready && previous != FileStatus.ready) {
      unawaited(ref.read(capabilityControllerProvider.notifier).retestUnverified());
    }
  });

  final lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      final now = state == AppLifecycleState.resumed;
      if (now == foreground) return;
      foreground = now;
      unawaited(reconcile());
    },
  );
  ref.onDispose(lifecycle.dispose);
  ref.onDispose(() => unawaited(runner?.stop()));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    started = true;
    unawaited(reconcile());
  });
}
