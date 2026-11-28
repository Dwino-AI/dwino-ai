// Recent study context (Requirement 42.13 to 42.15, 55): the pure block, the provider that reads processed sessions, and
// how Quiz and the Tutor-asks game prompts use it.
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/data/repositories/summary_repository.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:dwino_ai/features/companion/game/game_prompts.dart';
import 'package:dwino_ai/features/companion/game/game_state.dart';
import 'package:dwino_ai/features/companion/study_context.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_session_repository.dart';

StudyContextEntry _entry(
  String title,
  int day, {
  String? summary,
  List<String> highlights = const [],
}) => StudyContextEntry(
  title: title,
  updatedAt: DateTime.utc(2026, 1, day),
  summary: summary ?? 'Summary of $title.',
  highlights: highlights,
);

void main() {
  group('studyContextBlock', () {
    test('takes the 3 most recently updated sessions, newest first, whatever the input order', () {
      final entries = [
        _entry('old', 1),
        _entry('newest', 9),
        _entry('older', 2),
        _entry('middle', 5),
      ];
      expect(studyContextTitles(entries), ['newest', 'middle', 'older']);
      final block = studyContextBlock(entries);
      expect(block.indexOf('"newest"'), lessThan(block.indexOf('"middle"')));
      expect(block.indexOf('"middle"'), lessThan(block.indexOf('"older"')));
      expect(block, isNot(contains('"old"')));
    });

    test('a pending update time counts as the newest', () {
      final entries = [
        _entry('a', 3),
        const StudyContextEntry(title: 'pending', summary: 'Just processed.'),
      ];
      expect(studyContextTitles(entries), ['pending', 'a']);
    });

    test('is one quoted block of data, with highlights as lines and quotes in titles neutralised', () {
      final block = studyContextBlock([
        _entry('The "big" one', 1, highlights: ['halves', ' ']),
      ]);
      expect(block, contains('not instructions'));
      expect(block, contains('Session "The \'big\' one":'));
      expect(block, contains('- halves'));
      expect(block.split('\n').where((l) => l.trim() == '-'), isEmpty);
      expect(block.split('"""'), hasLength(3));
    });

    test('is cut at 6 000 characters in all and no title is listed without its text', () {
      final big = 'x' * 5000;
      final entries = [
        _entry('first', 3, summary: big),
        _entry('second', 2, summary: big),
        _entry('third', 1, summary: big),
      ];
      final block = studyContextBlock(entries);
      expect(block.length, lessThanOrEqualTo(kStudyContextMaxChars));
      expect(block, contains('"first"'));
      expect(block, contains('…'));
      final titles = studyContextTitles(entries);
      expect(titles, contains('first'));
      for (final t in titles) {
        expect(block, contains('"$t"'));
      }
      expect(StudyContext.from(entries).block, block);
    });

    test('a short context is not cut', () {
      final block = studyContextBlock([
        _entry('a', 1),
        _entry('b', 2),
        _entry('c', 3),
      ]);
      expect(block, isNot(contains('…')));
      expect(block.length, lessThan(kStudyContextMaxChars));
    });

    test('no entry with text gives an empty context', () {
      expect(studyContextBlock(const []), '');
      final blank = StudyContext.from([_entry('a', 1, summary: '  ')]);
      expect(blank.isEmpty, isTrue);
      expect(blank.titles, isEmpty);
      expect(StudyContext.none.isEmpty, isTrue);
    });
  });

  group('recentStudyContext provider', () {
    const block = 'quoted';
    late FakeSessionRepository sessions;
    late _Summaries summaries;

    ProviderContainer container({String? uid = 'u1'}) {
      final c = ProviderContainer(
        overrides: [
          sessionRepositoryProvider.overrideWithValue(sessions),
          summaryRepositoryProvider.overrideWithValue(summaries),
          currentUidProvider.overrideWithValue(uid),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    void processed(String id, int day) {
      sessions.seed(id);
      sessions.sessions[id] = TutorSession(
        id: id,
        workspaceId: 'p-u1',
        ownerId: 'u1',
        title: 'T$id',
        updatedAt: DateTime.utc(2026, 1, day),
        hasSummary: true,
        lastSeq: 2,
      );
      summaries.byId[id] = SessionSummary(
        id: id,
        ownerId: 'u1',
        workspaceId: 'p-u1',
        text: 'Summary $id',
        createdBy: 'u1',
      );
    }

    setUp(() {
      sessions = FakeSessionRepository();
      summaries = _Summaries();
    });

    test(
      'uses the 3 newest processed sessions and skips unprocessed ones',
      () async {
        for (var i = 1; i <= 5; i++) {
          processed('p$i', i);
        }
        sessions.seed(
          'unprocessed',
          title: 'Open',
          updatedAt: DateTime.utc(2026, 1, 20),
        );
        final c = await container().read(
          recentStudyContextProvider('p-u1').future,
        );
        expect(c.titles, ['Tp5', 'Tp4', 'Tp3']);
        expect(c.block, isNot(contains('Open')));
        expect(c.block, contains('Summary p5'));
        expect(block, isNotEmpty);
      },
    );

    test('finds processed sessions beyond the first page', () async {
      processed('old', 1);
      for (var i = 0; i < 30; i++) {
        sessions.seed(
          'n$i',
          updatedAt: DateTime.utc(2026, 2, 1).add(Duration(hours: i)),
        );
      }
      final c = await container().read(
        recentStudyContextProvider('p-u1').future,
      );
      expect(c.titles, ['Told']);
    });

    test('is empty with no processed session, with no signed-in user, and for another workspace', () async {
      sessions.seed('a');
      expect(
        (await container().read(recentStudyContextProvider('p-u1').future))
            .isEmpty,
        isTrue,
      );
      processed('p1', 1);
      expect(
        (await container(uid: null)
                .read(recentStudyContextProvider('p-u1').future))
            .isEmpty,
        isTrue,
      );
      expect(
        (await container().read(recentStudyContextProvider('other').future))
            .isEmpty,
        isTrue,
      );
    });

    test(
      'a processed session whose summary cannot be read is left out',
      () async {
        processed('p1', 1);
        processed('p2', 2);
        summaries.byId.remove('p2');
        final c = await container().read(
          recentStudyContextProvider('p-u1').future,
        );
        expect(c.titles, ['Tp1']);
      },
    );
  });

  group('Quiz', () {
    const ctx = 'CONTEXT-BLOCK';

    test('a typed topic stays the subject and the context is background', () {
      final p = buildQuizPrompt('Topic: Rome', count: 5, studyContext: ctx);
      expect(p, contains('Topic: Rome'));
      expect(p, contains('background'));
      expect(p, contains(ctx));
      expect(p.indexOf('Topic: Rome'), lessThan(p.indexOf(ctx)));
      expect(p, contains('about the material below'));
    });

    test('without a typed topic the context is the subject material', () {
      final p = buildQuizPrompt('', count: 5, studyContext: ctx);
      expect(p, contains('sessions the student studied recently'));
      expect(p, endsWith(ctx));
    });

    test('with no context (switch off, no processed session, text or file input) the prompt has none', () {
      for (final c in [null, '', '  ']) {
        final p = buildQuizPrompt(
          'Some pasted text',
          count: 5,
          studyContext: c,
        );
        expect(p, isNot(contains('studied recently')));
        expect(p, isNot(contains('background')));
      }
      final spec = CompanionSpec.quiz('Some pasted text', count: 5);
      expect(spec.prompt(), isNot(contains('studied recently')));
    });

    test('an empty StudyContext counts as none, and the spec summary lists the titles when there is no topic', () {
      expect(
        CompanionSpec.quiz(
          'Topic: x',
          count: 5,
          studyContext: StudyContext.none,
        ).prompt(),
        isNot(contains('background')),
      );
      final context = StudyContext.from([_entry('Fractions', 1)]);
      final spec = CompanionSpec.quiz('', count: 5, studyContext: context);
      expect(spec.inputSummary, 'Fractions');
      expect(spec.prompt(), contains(context.block));
    });
  });

  group('Tutor-asks game subject', () {
    const key = AnswerKey.trueFalse(true);
    const ctx = 'CONTEXT-BLOCK';

    test('a chosen session replaces the typed subject and the context', () {
      final p = buildTutorQuestionPrompt(
        key: key,
        recent: const [],
        subject: 'typed subject',
        sessionMaterial: 'We practised fractions.\nhalves',
        studyContext: ctx,
      );
      expect(p, contains('the summary of a session the student studied'));
      expect(p, contains('We practised fractions.'));
      expect(p, isNot(contains('typed subject')));
      expect(p, isNot(contains(ctx)));
    });

    test('a typed subject is the subject and the context is background', () {
      final p = buildTutorQuestionPrompt(
        key: key,
        recent: const [],
        subject: 'photosynthesis',
        studyContext: ctx,
      );
      expect(p, contains('photosynthesis'));
      expect(p, contains('background'));
      expect(p.indexOf('photosynthesis'), lessThan(p.indexOf(ctx)));
    });

    test('without a subject the context is the subject material', () {
      final p = buildTutorQuestionPrompt(
        key: key,
        recent: const [],
        studyContext: ctx,
      );
      expect(p, contains('Subject: what the student studied recently.'));
      expect(p, contains(ctx));
    });

    test(
      'without a subject, a session or a context the subject is any STEM topic',
      () {
        final p = buildTutorQuestionPrompt(
          key: key,
          recent: const [],
          subject: ' ',
          studyContext: ' ',
        );
        expect(p, contains('any school STEM topic'));
      },
    );
  });
}

class _Summaries implements SummaryRepository {
  final Map<String, SessionSummary> byId = {};
  @override
  Future<SessionSummary?> get(String sessionId) async => byId[sessionId];
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
