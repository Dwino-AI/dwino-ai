import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/sessions/session_config.dart';
import 'package:dwino_ai/core/sessions/session_list_logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/config_fixtures.dart';

SessionItem item(String id, DateTime? at) => SessionItem(id: id, title: id, updatedAt: at);

void main() {
  group('session list logic', () {
    test('merge keeps newest first, a pending timestamp first, and replaces repeated ids', () {
      final a = item('a', DateTime.utc(2026, 1, 1));
      final b = item('b', DateTime.utc(2026, 1, 3));
      final pending = item('p', null);
      final merged = mergeSessionPage([a, b], [pending, item('a', DateTime.utc(2026, 1, 5))]);
      expect(merged.map((s) => s.id), ['p', 'a', 'b']);
      expect(merged.where((s) => s.id == 'a'), hasLength(1));
      expect(merged[1].updatedAt, DateTime.utc(2026, 1, 5));
    });

    test('a renamed row keeps every other field, including hasTurn', () {
      final at = DateTime.utc(2026, 1, 1);
      final renamed = SessionItem(
        id: 'a',
        title: 'Old',
        updatedAt: at,
        needsUpdate: true,
        hasSummary: true,
        hasTurn: true,
      ).copyWith(title: 'New');
      expect(renamed.title, 'New');
      expect(
        (renamed.id, renamed.updatedAt, renamed.needsUpdate, renamed.hasSummary, renamed.hasTurn),
        ('a', at, true, true, true),
      );
    });
    test('equal times order by id so paging is stable', () {
      final t = DateTime.utc(2026, 1, 1);
      expect(mergeSessionPage(const [], [item('b', t), item('a', t)]).map((s) => s.id), ['a', 'b']);
    });

    test('titles are trimmed, stripped of control characters and limited to 1 to 120', () {
      expect(validSessionTitle('  Algebra  '), 'Algebra');
      expect(validSessionTitle('a\u0000b\n'), 'ab');
      expect(validSessionTitle('   '), isNull);
      expect(validSessionTitle(''), isNull);
      expect(validSessionTitle('x' * 120), 'x' * 120);
      expect(validSessionTitle('x' * 121), isNull);
    });

    test('day labels follow the local calendar', () {
      final now = DateTime(2026, 11, 21, 9);
      expect(dayLabelOf(DateTime(2026, 11, 21, 0, 5), now), DayLabel.today);
      expect(dayLabelOf(DateTime(2026, 11, 20, 23, 59), now), DayLabel.yesterday);
      expect(dayLabelOf(DateTime(2026, 11, 19), now), DayLabel.other);
    });

    test('a session of a newer app version becomes a read-only row, one without an id is dropped', () {
      final forward = SessionItem.from(Forward<TutorSession>(raw: {'id': 'x', 'title': 'T'}, schemaVersion: 9))!;
      expect(forward.needsUpdate, isTrue);
      expect(forward.id, 'x');
      expect(SessionItem.from(const Forward<TutorSession>(raw: {'title': 'T'}, schemaVersion: 9)), isNull);
      final current = SessionItem.from(
        Current(TutorSession(id: 'c', workspaceId: 'w', ownerId: 'u', title: 'C', thumbnail: Uint8List.fromList([1]))),
      )!;
      expect(current.needsUpdate, isFalse);
      expect(current.thumbnail, [1]);
    });
  });

  group('session config', () {
    test('resolves a model for every role of the defaults', () {
      final models = resolveSessionModels(defaultSettings.models, defaultSettings.pricing);
      expect(models.keys.toSet(), {for (final r in ModelRole.values) r.wire});
      expect(models['tutor_llm'], defaultSettings.models.roles[ModelRole.tutorLlm]!.modelId);
    });

    test('the fingerprint is stable and changes with the model, price version or settings', () {
      final base = sessionConfigVersion(defaultSettings.models, defaultSettings.pricing);
      expect(base, matches(RegExp(r'^cfg1-[0-9a-f]{8}$')));
      expect(sessionConfigVersion(defaultSettings.models, defaultSettings.pricing), base);

      final entry = defaultSettings.models.roles[ModelRole.tutorLlm]!;
      final slower = ModelsConfig(
        roles: {
          ...defaultSettings.models.roles,
          ModelRole.tutorLlm: ModelEntry(
            modelId: entry.modelId,
            enabled: true,
            maxOutputTokens: entry.maxOutputTokens + 1,
            timeoutMs: entry.timeoutMs,
            fallbackRole: entry.fallbackRole,
            inputModalities: entry.inputModalities,
            streaming: entry.streaming,
          ),
        },
      );
      expect(sessionConfigVersion(slower, defaultSettings.pricing), isNot(base));
    });

    test('a disabled role without a fallback is left out', () {
      final entry = defaultSettings.models.roles[ModelRole.summaryLlm]!;
      final models = ModelsConfig(
        roles: {
          ...defaultSettings.models.roles,
          ModelRole.summaryLlm: ModelEntry(
            modelId: entry.modelId,
            enabled: false,
            maxOutputTokens: entry.maxOutputTokens,
            timeoutMs: entry.timeoutMs,
            inputModalities: entry.inputModalities,
            streaming: entry.streaming,
          ),
        },
      );
      expect(resolveSessionModels(models, defaultSettings.pricing).containsKey('summary_llm'), isFalse);
    });
  });
}
