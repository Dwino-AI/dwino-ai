import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/sessions/session_deletion.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/config_fixtures.dart';
import '../../helpers/fake_config_repository.dart';
import '../../helpers/fake_session_repository.dart';

Future<(ProviderContainer, FakeSessionRepository, SharedPreferences)> _setup({
  Map<String, Object> prefsValues = const {},
  String? uid = 'u1',
}) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final repo = FakeSessionRepository();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionRepositoryProvider.overrideWithValue(repo),
      currentUidProvider.overrideWithValue(uid),
      remoteSettingsServiceProvider.overrideWithValue(
        RemoteSettingsService(
          repository: FakeConfigRepository(),
          store: MemoryLastValidStore(),
          defaults: defaultSettings,
          minFetchInterval: Duration.zero,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return (container, repo, prefs);
}

void main() {
  group('SessionList', () {
    test('loads the first 25 newest sessions and then the next page', () async {
      final (c, repo, _) = await _setup();
      for (var i = 0; i < 40; i++) {
        repo.seed('s$i', updatedAt: DateTime.utc(2026, 1, 1).add(Duration(hours: i)));
      }
      repo.seed('other-workspace', workspaceId: 'p-other', updatedAt: DateTime.utc(2027));
      repo.seed('other-owner', ownerId: 'u2', updatedAt: DateTime.utc(2027));

      final first = await c.read(sessionListProvider('p-u1').future);
      expect(first.items, hasLength(25));
      expect(first.items.first.id, 's39');
      expect(first.hasMore, isTrue);

      await c.read(sessionListProvider('p-u1').notifier).loadMore();
      final all = c.read(sessionListProvider('p-u1')).value!;
      expect(all.items, hasLength(40));
      expect(all.hasMore, isFalse);
      expect(all.items.last.id, 's0');
    });

    test('signed out gives an empty list', () async {
      final (c, repo, _) = await _setup(uid: null);
      repo.seed('s1');
      expect((await c.read(sessionListProvider('p-u1').future)).items, isEmpty);
    });

    test('rename changes the row at once and persists', () async {
      final (c, repo, _) = await _setup();
      repo.seed('s1', title: 'Old');
      await c.read(sessionListProvider('p-u1').future);
      final ok = await c.read(sessionListProvider('p-u1').notifier).rename('s1', '  New name ');
      expect(ok, isTrue);
      expect(c.read(sessionListProvider('p-u1')).value!.items.single.title, 'New name');
      expect(repo.sessions['s1']!.title, 'New name');
    });

    test('a failed rename goes back, and an invalid name is refused without a write', () async {
      final (c, repo, _) = await _setup();
      repo.seed('s1', title: 'Old');
      await c.read(sessionListProvider('p-u1').future);
      final notifier = c.read(sessionListProvider('p-u1').notifier);
      expect(await notifier.rename('s1', '   '), isFalse);
      repo.failRename = true;
      expect(await notifier.rename('s1', 'New'), isFalse);
      expect(c.read(sessionListProvider('p-u1')).value!.items.single.title, 'Old');
    });

    test('delete reports progress per batch of 400 and removes the row', () async {
      final (c, repo, prefs) = await _setup();
      repo.seed('s1', events: 1000);
      repo.seed('s2');
      await c.read(sessionListProvider('p-u1').future);
      final progress = <int>[];
      c.listen(sessionListProvider('p-u1'), (_, next) {
        final n = next.value?.deleting['s1'];
        if (n != null) progress.add(n);
      });
      expect(await c.read(sessionListProvider('p-u1').notifier).delete('s1'), isTrue);
      expect(progress, containsAllInOrder([400, 800, 1000]));
      final state = c.read(sessionListProvider('p-u1')).value!;
      expect(state.items.map((s) => s.id), ['s2']);
      expect(state.deleting, isEmpty);
      expect(repo.sessions.containsKey('s1'), isFalse);
      expect(prefs.getStringList('sessions.pending_delete.u1'), isNull);
    });

    test('an interrupted deletion keeps its mark and the next start finishes it', () async {
      final (c, repo, prefs) = await _setup();
      repo.seed('s1', events: 1000);
      await c.read(sessionListProvider('p-u1').future);
      repo.failDeleteAtBatch = 2;
      expect(await c.read(sessionListProvider('p-u1').notifier).delete('s1'), isFalse);
      expect(prefs.getStringList('sessions.pending_delete.u1'), ['s1']);
      expect(repo.sessions.containsKey('s1'), isTrue); // the session goes last
      expect(repo.eventCounts['s1'], 600);

      // A new run of the app: a fresh container over the same preferences and data.
      final restarted = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          sessionRepositoryProvider.overrideWithValue(repo),
          currentUidProvider.overrideWithValue('u1'),
        ],
      );
      addTearDown(restarted.dispose);
      await restarted.read(sessionDeletionResumeProvider.future);
      expect(repo.sessions.containsKey('s1'), isFalse);
      expect(repo.eventCounts.containsKey('s1'), isFalse);
      expect(prefs.getStringList('sessions.pending_delete.u1'), isNull);
    });
  });

  group('SessionDeletionService', () {
    test('a failing resume leaves the mark for the next start', () async {
      final (_, repo, prefs) = await _setup(
        prefsValues: {
          'sessions.pending_delete.u1': ['s1', 's2'],
        },
      );
      repo.seed('s1', events: 500);
      repo.seed('s2');
      repo.failDeleteAtBatch = 1;
      final service = SessionDeletionService(repo, PendingDeletionStore(prefs, 'u1'));
      expect(await service.resumePending(), ['s2']);
      expect(prefs.getStringList('sessions.pending_delete.u1'), ['s1']);
      expect(await service.resumePending(), ['s1']);
      expect(prefs.getStringList('sessions.pending_delete.u1'), isNull);
    });

    test('resuming a session that is already gone completes', () async {
      final (_, repo, prefs) = await _setup(
        prefsValues: {
          'sessions.pending_delete.u1': ['gone'],
        },
      );
      final service = SessionDeletionService(repo, PendingDeletionStore(prefs, 'u1'));
      expect(await service.resumePending(), ['gone']);
    });
  });

  group('SessionStarter', () {
    test('creates a session in the Personal_Workspace with models, version and device', () async {
      final (c, repo, _) = await _setup();
      final id = await c.read(sessionStarterProvider.notifier).start('p-u1', title: 'New session');
      expect(id, isNotNull);
      final s = repo.sessions[id]!;
      expect(s.workspaceId, 'p-u1');
      expect(s.ownerId, 'u1');
      expect(s.title, 'New session');
      expect(s.models['tutor_llm'], isNotEmpty);
      expect(s.configVersion, startsWith('cfg1-'));
      expect(s.lease!.deviceId, hasLength(32));
    });

    test('a Teacher_Workspace needs an assignment, so Release 1 does not start there', () async {
      final (c, repo, _) = await _setup();
      expect(await c.read(sessionStarterProvider.notifier).start('w-teacher', title: 'x'), isNull);
      expect(repo.calls, isNot(contains('create')));
    });

    test('a failed creation returns null and clears the busy flag', () async {
      final (c, repo, _) = await _setup();
      repo.failCreate = true;
      expect(await c.read(sessionStarterProvider.notifier).start('p-u1', title: 'x'), isNull);
      expect(c.read(sessionStarterProvider), isFalse);
    });
  });
}
