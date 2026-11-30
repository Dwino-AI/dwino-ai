import 'dart:convert';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_gateway.dart' show CostConfirmation;
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_logic.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_pages.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class _Repo implements CompanionRepository {
  final saved = <CompanionResult>[];
  @override
  Future<Page<CompanionResult>> list(String uid, String workspaceId, {PageCursor? after, int? limit}) async =>
      Page(items: saved);
  @override
  Future<String> save(String uid, CompanionResult result) async {
    saved.add(result);
    return 'r${saved.length}';
  }

  @override
  Future<void> delete(String uid, String resultId) async {}
}

CompanionResult _stored(String input, String output, {ProducedBy by = ProducedBy.cloud, String? model = 'gem-1'}) =>
    CompanionResult(
      id: 's1',
      workspaceId: 'w1',
      tool: CompanionTool.summarize,
      input: input,
      output: output,
      producedBy: by,
      modelId: model,
      createdAt: DateTime(2025, 1, 2),
      updatedAt: DateTime(2025, 1, 2),
    );

// A 1x1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  setUpAll(loadAppFonts);

  group('logic', () {
    test('cloud runs need a connection; on-device runs do not when preferred and ready', () {
      bool can({bool online = false, bool ready = true, bool prefers = true, bool image = false, bool reads = true}) =>
          canStartRun(
            online: online,
            deviceReady: ready,
            prefersDevice: prefers,
            imageInput: image,
            deviceReadsImages: reads,
          );
      expect(can(online: true, ready: false, prefers: false), isTrue);
      expect(can(), isTrue);
      expect(can(ready: false), isFalse);
      expect(can(prefers: false), isFalse);
      expect(can(image: true, reads: false), isFalse);
      expect(can(image: true), isTrue);
    });

    test('image route follows the device capability (Apple: cloud)', () {
      expect(imageRoute(const HybridCapabilities(supportsImage: true, maxInputTokens: 1)), ImageRoute.onDevice);
      expect(imageRoute(const HybridCapabilities(supportsImage: false, maxInputTokens: 1)), ImageRoute.cloud);
    });

    test('text and file input are checked', () async {
      expect(textProblem('  '), InputProblem.empty);
      expect(textProblem('x' * (kCompanionMaxInputChars + 1)), InputProblem.tooLong);
      expect(textProblem('hello'), isNull);
      final text = await readCompanionFile(
        'a.txt',
        Uint8List.fromList(utf8.encode(' hello ')),
        maxFileBytes: 1000,
        allowImage: false,
      );
      expect((text as TextInput).text, 'hello');
      expect(
        () => readCompanionFile('a.png', _png, maxFileBytes: 1000, allowImage: false),
        throwsA(isA<InputException>().having((e) => e.problem, 'problem', InputProblem.imageNotAllowed)),
      );
    });

    test('quiz material and session scoring', () {
      expect(quizMaterial(QuizSource.topic, ' Rome '), 'Topic: Rome');
      expect(quizMaterial(QuizSource.text, ' abc '), 'abc');
      expect(quizMaterial(QuizSource.text, ' '), '');
      final s = QuizSession(const [
        QuizQuestion(question: 'q', options: ['a', 'b'], answerIndex: 1, explanation: ''),
      ]);
      s.answer(0, 5);
      expect(s.isAnswered(0), isFalse);
      s.answer(0, 0);
      expect(s.score, 0);
      s.answer(0, 1); // an answer can be changed
      expect(s.score, 1);
    });

    test('invalid generated quiz items are dropped', () {
      final out = parseQuiz(
        jsonEncode({
          'questions': [
            {
              'question': 'ok',
              'options': ['a', 'b'],
              'answerIndex': 0,
            },
            {
              'question': 'bad index',
              'options': ['a', 'b'],
              'answerIndex': 7,
            },
            {
              'question': 'dup',
              'options': ['a', 'a'],
              'answerIndex': 0,
            },
            {
              'question': 'one',
              'options': ['a'],
              'answerIndex': 0,
            },
          ],
        }),
      );
      expect(out!.questions.map((q) => q.question), ['ok']);
    });
  });

  group('providers', () {
    test('translation language is remembered per user', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      String? uid = 'u1';
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentUidProvider.overrideWith((ref) => uid),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(translateTargetProvider), CompanionLanguage.en);
      await container.read(translateTargetProvider.notifier).set(CompanionLanguage.fr);
      expect(container.read(translateTargetProvider), CompanionLanguage.fr);
      expect(prefs.getString('companion.translateLanguage.u1'), 'fr');
      expect(prefs.getString('companion.translateLanguage.u2'), isNull);
    });
  });

  group('pages', () {
    late _Repo repo;
    late List<InferenceJob> jobs;
    late List<InferenceResult> answers;
    late List<CompanionResult> stored;

    Future<void> pump(
      WidgetTester tester,
      Widget page, {
      bool online = true,
      bool ready = false,
      bool reads = true,
      CompanionTool tool = CompanionTool.summarize,
      double textScale = 1.0,
      Size size = const Size(800, 2400),
    }) async {
      setWindow(tester, size);
      final controller = CompanionController(
        run: (job, {CostConfirmation? confirm}) async {
          jobs.add(job);
          return answers.removeAt(0);
        },
        repository: repo,
        flag: (_) => true,
        maxResultBytes: () => 20480,
        uid: () => 'u1',
        log: (_) {},
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            companionControllerProvider.overrideWithValue(controller),
            companionRunGateProvider.overrideWithValue(
              CompanionRunGate(online: online, deviceReady: ready, prefersDevice: ready, deviceReadsImages: reads),
            ),
            translateTargetProvider.overrideWith(_FixedTarget.new),
            companionResultsProvider('w1', tool).overrideWith((ref) async => stored),
            limitsConfigProvider.overrideWithValue(const LimitsConfig(
              dailyRequestsPerUser: 1,
              dailyRequestsPerWorkspace: 1,
              reservationsPerMinute: 1,
              uploadMaxBytes: 1000000,
              turnVideoMaxBytes: 1,
              turnMaxSeconds: 1,
              companionResultMaxBytes: 20480,
            )),
          ],
          child: testApp(page, textScale: textScale),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder button(String label) => find.widgetWithText(PrimaryButton, label);
    bool enabled(WidgetTester t, String label) => t.widget<PrimaryButton>(button(label)).onPressed != null;

    setUp(() {
      repo = _Repo();
      jobs = [];
      answers = [];
      stored = [];
    });

    testWidgets('summarize runs and shows the producing model; empty text is refused', (tester) async {
      answers = [const InferenceDone(text: '{"summary": "Short."}', producedBy: ProducedBy.onDevice)];
      await pump(tester, const SummarizePage(workspaceId: 'w1'));
      await tester.tap(button('Summarize'));
      await tester.pump();
      expect(find.text('Add some text first.'), findsOneWidget);
      expect(jobs, isEmpty);
      await tester.enterText(find.byType(TextField), 'A long text.');
      await tester.tap(button('Summarize'));
      await tester.pumpAndSettle();
      expect(find.text('Short.'), findsOneWidget);
      expect(find.text('Made on this device'), findsOneWidget);
      expect(repo.saved.single.tool, CompanionTool.summarize);
    });

    testWidgets('offline: cloud run disabled, stored results still open', (tester) async {
      stored = [_stored('Old text', '{"summary": "Old summary."}')];
      await pump(tester, const SummarizePage(workspaceId: 'w1'), online: false);
      expect(enabled(tester, 'Summarize'), isFalse);
      expect(find.textContaining('You are offline'), findsOneWidget);
      await tester.ensureVisible(find.text('Old text'));
      await tester.tap(find.text('Old text'));
      await tester.pumpAndSettle();
      expect(find.text('Old summary.'), findsOneWidget);
      expect(find.text('Made in the cloud by gem-1'), findsWidgets);
    });

    testWidgets('offline with a ready on-device model: run is allowed', (tester) async {
      await pump(tester, const SummarizePage(workspaceId: 'w1'), online: false, ready: true);
      expect(enabled(tester, 'Summarize'), isTrue);
    });

    testWidgets('translate shows the image route note and uses the remembered language', (tester) async {
      await pump(tester, const TranslatePage(workspaceId: 'w1'), tool: CompanionTool.translate, reads: false);
      expect(find.text('Photos are read in the cloud on this device, which can use credits.'), findsOneWidget);
    });

    testWidgets('translate shows the on-device image note where the device reads images', (tester) async {
      await pump(tester, const TranslatePage(workspaceId: 'w1'), tool: CompanionTool.translate);
      expect(find.textContaining('read on this device'), findsOneWidget);
    });

    testWidgets('translate text uses the remembered target language', (tester) async {
      answers = [const InferenceDone(text: '{"translation": "Bonjour"}', producedBy: ProducedBy.cloud, modelId: 'm')];
      await pump(tester, const TranslatePage(workspaceId: 'w1'), tool: CompanionTool.translate);
      await tester.enterText(find.byType(TextField).last, 'Hello');
      await tester.tap(button('Translate'));
      await tester.pumpAndSettle();
      expect(jobs.single.prompt, contains('French'));
      expect(find.text('Bonjour'), findsOneWidget);
      expect(find.text('Made in the cloud by m'), findsOneWidget);
    });

    testWidgets('quiz drops invalid questions and says so; large text does not overflow', (tester) async {
      final json = jsonEncode({
        'questions': [
          for (var i = 0; i < 3; i++)
            {
              'question': 'Question number $i?',
              'options': ['one', 'two', 'three'],
              'answerIndex': 1,
              'explanation': 'Because.',
            },
          {
            'question': 'broken',
            'options': ['x'],
            'answerIndex': 0,
          },
        ],
      });
      answers = [InferenceDone(text: json, producedBy: ProducedBy.cloud, modelId: 'gemini-very-long-model-name-x')];
      await pump(
        tester,
        const QuizPage(workspaceId: 'w1'),
        tool: CompanionTool.quiz,
        textScale: 2.0,
        size: const Size(400, 4000),
      );
      await tester.enterText(find.byType(TextField).first, 'Rome');
      await tester.ensureVisible(button('Make quiz'));
      await tester.tap(button('Make quiz'));
      await tester.pumpAndSettle();
      expect(jobs.single.prompt, contains('Topic: Rome'));
      expect(find.textContaining('Only 3 of 5 questions were usable'), findsOneWidget);
      expect(find.text('Question 1 of 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _FixedTarget extends TranslateTarget {
  @override
  CompanionLanguage build() => CompanionLanguage.fr;
}
