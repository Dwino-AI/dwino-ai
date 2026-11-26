import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/sync/sync_sources.dart';
import 'package:flutter_test/flutter_test.dart';

final t = DateTime.utc(2026, 3, 1);

TutorSession session({String observation = 'Struggles with fractions.', DateTime? updatedAt}) => TutorSession(
  id: 's1',
  workspaceId: 'p-u',
  ownerId: 'u',
  title: 'T',
  observation: observation,
  updatedAt: updatedAt,
);

void main() {
  group('sessions', () {
    test('an observation becomes an observation document of its workspace, dated by updatedAt', () {
      final change = sessionChange(Current(session(updatedAt: t)))!;
      expect(change.updatedAt, t);
      final doc = change.upsert!;
      expect(
        (doc.docId, doc.kind, doc.workspaceId, doc.ownerId, doc.date),
        ('sessions/s1', IndexKind.observation, 'p-u', 'u', t),
      );
      expect(doc.text, 'Struggles with fractions.');
    });
    test('a blank observation removes the entry instead of indexing nothing', () {
      final change = sessionChange(Current(session(observation: '  \n', updatedAt: t)))!;
      expect(change.upsert, isNull);
      expect(change.remove, ['sessions/s1']);
    });
    test('a write whose server time is not known yet is skipped', () {
      expect(sessionChange(Current(session())), isNull);
    });
    test('a session of a newer schema is not indexed but the checkpoint can move past it', () {
      final change = sessionChange(Forward(raw: {'updatedAt': t}, schemaVersion: 9))!;
      expect(change.updatedAt, t);
      expect(change.upsert, isNull);
      expect(change.remove, isEmpty);
    });
  });

  test('a summary joins its text and highlights', () {
    final change = summaryChange(
      SessionSummary(
        id: 's1',
        ownerId: 'u',
        workspaceId: 'p-u',
        text: 'Fractions.',
        highlights: ['Common denominators'],
        createdBy: 'u',
        createdAt: t,
        updatedAt: t,
      ),
    )!;
    expect(change.upsert!.docId, 'sessionSummaries/s1');
    expect(change.upsert!.kind, IndexKind.summary);
    expect(change.upsert!.text, 'Fractions.\nCommon denominators');
  });

  group('companion results', () {
    test('the strings of the JSON output are indexed with the input, never the keys', () {
      final change = companionChange(
        'u',
        CompanionResult(
          id: 'c1',
          workspaceId: 'p-u',
          tool: CompanionTool.quiz,
          input: 'Photosynthesis',
          output: '{"questions":[{"q":"What do plants make?","options":["Sugar","Salt"],"answer":0}]}',
          producedBy: ProducedBy.cloud,
          updatedAt: t,
        ),
      )!;
      final doc = change.upsert!;
      expect(doc.docId, 'companionResults/c1');
      expect(doc.kind, IndexKind.companion);
      expect(doc.ownerId, 'u');
      expect(doc.text, 'Photosynthesis\nWhat do plants make?\nSugar\nSalt');
      expect(doc.text, isNot(contains('questions')));
    });
    test('a game round indexes questions, options and explanations but not the mode, type or outcome labels', () {
      final change = companionChange(
        'u',
        CompanionResult(
          id: 'c2',
          workspaceId: 'p-u',
          tool: CompanionTool.game,
          output:
              '{"mode":"tutorAsks","score":3,"claims":[{"mode":"tutorAsks","type":"trueFalse","text":"Water boils at 100C",'
              '"truth":true,"studentSaysTrue":true,"explanation":"At sea level.","outcome":"correctAnswer","delta":1},'
              '{"mode":"tutorAsks","type":"multipleChoice","text":"Which gas?","options":["Oxygen","Carbon dioxide"],'
              '"correctIndex":1,"studentChoice":0,"explanation":"Plants take it in.","outcome":"wrongAnswer","delta":-5}]}',
          producedBy: ProducedBy.cloud,
          updatedAt: t,
        ),
      )!;
      expect(
        change.upsert!.text,
        'Water boils at 100C\nAt sea level.\nWhich gas?\nOxygen\nCarbon dioxide\nPlants take it in.',
      );
    });
    test('summaries and translations are indexed by their text', () {
      for (final (tool, out) in [
        (CompanionTool.summarize, '{"summary":"Plants make sugar."}'),
        (CompanionTool.translate, '{"translation":"Les plantes font du sucre."}'),
      ]) {
        final doc = companionChange(
          'u',
          CompanionResult(
            id: 'c3',
            workspaceId: 'p-u',
            tool: tool,
            output: out,
            producedBy: ProducedBy.cloud,
            updatedAt: t,
          ),
        )!.upsert!;
        expect(doc.text, out.split('"')[3]);
      }
    });
    test('output that is not JSON is used as it is', () => expect(plainTextOf('plain words'), 'plain words'));
  });

  group('tombstones', () {
    Tombstone tomb(String collection) =>
        Tombstone(id: 'x', collection: collection, docId: 'd1', updatedAt: t, purgeAt: t);
    test('a deleted session removes its observation and its summary', () {
      expect(tombstoneChange(tomb('sessions'))!.remove, ['sessions/d1', 'sessionSummaries/d1']);
    });
    test('a deleted companion result removes its entry; an unknown collection removes nothing', () {
      expect(tombstoneChange(tomb('companionResults'))!.remove, ['companionResults/d1']);
      expect(tombstoneChange(tomb('other'))!.remove, isEmpty);
    });
  });
}
