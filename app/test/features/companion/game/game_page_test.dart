import 'package:dwino_ai/core/ai/ai_gateway.dart' show CostConfirmation;
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/companion_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:dwino_ai/features/companion/game/game_page.dart';
import 'package:dwino_ai/features/companion/game/game_providers.dart';
import 'package:dwino_ai/features/companion/game/game_round.dart';
import 'package:dwino_ai/features/companion/game/game_state.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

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

const _claim = '{"question": "Water boils at 100 C at sea level.", "explanation": "That is the boiling point."}';
const _choice =
    '{"question": "Which gas do plants take in?", "options": ["Oxygen", "Carbon dioxide", "Helium", "Neon"], '
    '"explanation": "Plants use carbon dioxide for photosynthesis."}';
const _answer = '{"answer": "Light is faster than sound.", "explanation": "Light travels much faster."}';

/// Scripted draws: the Tutor question keys and the truth values of the Student-asks answers.
class _Draw implements GameDraw {
  final List<AnswerKey> keys;
  final List<bool> truths;
  _Draw(this.keys, this.truths);
  @override
  AnswerKey tutorKey() => keys.removeAt(0);
  @override
  bool studentTruth() => truths.removeAt(0);
}

void main() {
  setUpAll(loadAppFonts);

  late _Repo repo;
  late List<InferenceJob> jobs;
  late List<InferenceResult> answers;
  late List<AnswerKey> keys;
  late List<bool> truths;
  var gameOn = true;

  Future<void> pump(WidgetTester tester) async {
    setWindow(tester, const Size(800, 2400));
    final controller = CompanionController(
      run: (job, {CostConfirmation? confirm}) async {
        jobs.add(job);
        return answers.removeAt(0);
      },
      repository: repo,
      flag: (f) => f == Flag.game && gameOn,
      maxResultBytes: () => 20480,
      uid: () => 'u1',
      log: (_) {},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          companionControllerProvider.overrideWithValue(controller),
          companionRunGateProvider.overrideWithValue(
            const CompanionRunGate(online: true, deviceReady: false, prefersDevice: false, deviceReadsImages: false),
          ),
          gameScoresProvider.overrideWithValue(kDefaultGameScores),
          gameDrawProvider.overrideWithValue(_Draw(keys, truths)),
          companionResultsProvider('w1', CompanionTool.game).overrideWith((ref) async => const []),
        ],
        child: testApp(const GamePage(workspaceId: 'w1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.widgetWithText(PrimaryButton, label);

  setUp(() {
    repo = _Repo();
    jobs = [];
    answers = [];
    keys = [];
    truths = [];
    gameOn = true;
  });

  testWidgets('a Tutor-asks round of 10 true/false questions is scored by the app and stored once', (tester) async {
    keys = List.filled(kClaimsPerRound, const AnswerKey.trueFalse(true), growable: true);
    answers = [
      for (var i = 0; i < kClaimsPerRound; i++)
        InferenceDone(
          text: _claim,
          producedBy: i == 3 ? ProducedBy.cloud : ProducedBy.onDevice,
          modelId: i == 3 ? 'gemini-x' : null,
        ),
    ];
    await pump(tester);

    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(jobs.single.prompt, contains('must be TRUE'));
    expect(find.text('Water boils at 100 C at sea level.'), findsOneWidget);

    for (var i = 0; i < kClaimsPerRound; i++) {
      await tester.tap(button('True'));
      await tester.pumpAndSettle();
      expect(find.text('Right!'), findsOneWidget);
      expect(find.text('Score: ${5 * (i + 1)}'), findsOneWidget);
      if (i < kClaimsPerRound - 1) {
        await tester.tap(button('Next question'));
        await tester.pumpAndSettle();
      }
    }

    expect(find.text('Round complete'), findsOneWidget);
    expect(repo.saved, hasLength(1));
    final saved = repo.saved.single;
    expect(saved.tool, CompanionTool.game);
    expect(saved.producedBy, ProducedBy.cloud);
    expect(saved.modelId, 'gemini-x');
    final round = (CompanionOutput.decode(CompanionTool.game, saved.output) as GameRoundOutput).round;
    expect(round.claims, hasLength(kClaimsPerRound));
    expect(round.score, 50);
    expect(button('New round'), findsOneWidget);
  });

  testWidgets('Student-asks: false answer flagged with a reason is validated by the model', (tester) async {
    truths = [false];
    answers = [
      const InferenceDone(text: _answer, producedBy: ProducedBy.onDevice),
      const InferenceDone(text: '{"reasonValid": true}', producedBy: ProducedBy.onDevice),
    ];
    await pump(tester);

    await tester.tap(find.text('You ask'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Your question'), 'Is light faster than sound?');
    await tester.tap(button('Ask the Tutor'));
    await tester.pumpAndSettle();
    expect(jobs.first.prompt, contains('FALSE'));
    expect(find.text('Light is faster than sound.'), findsOneWidget);

    await tester.tap(find.text('False'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Why is it false? (optional)'), 'It is wrong.');
    await tester.enterText(find.widgetWithText(TextField, 'What is the correct answer? (optional)'), 'Sound is slower.');
    await tester.tap(button('Submit'));
    await tester.pumpAndSettle();

    expect(jobs, hasLength(2));
    expect(jobs[1].prompt, contains('Sound is slower.'));
    expect(find.text('Well spotted, and your reason and answer are right.'), findsOneWidget);
    expect(find.text('Score: 15'), findsOneWidget);
  });

  testWidgets('Tutor-asks multiple choice: the app scores the chosen option against the sealed index', (tester) async {
    keys = [const AnswerKey.multipleChoice(1), const AnswerKey.multipleChoice(3)];
    answers = [
      const InferenceDone(text: _choice, producedBy: ProducedBy.onDevice),
      const InferenceDone(text: _choice, producedBy: ProducedBy.onDevice),
    ];
    await pump(tester);

    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(jobs.first.prompt, contains('zero-based index 1'));
    expect(find.text('Which gas do plants take in?'), findsOneWidget);
    await tester.tap(find.text('Carbon dioxide'));
    await tester.pumpAndSettle();
    expect(find.text('Right!'), findsOneWidget);
    expect(find.text('Correct answer: Carbon dioxide'), findsOneWidget);
    expect(find.text('Score: 5'), findsOneWidget);

    await tester.tap(button('Next question'));
    await tester.pumpAndSettle();
    expect(jobs[1].prompt, contains('zero-based index 3'));
    await tester.tap(find.text('Helium'));
    await tester.pumpAndSettle();
    expect(find.text('Not quite.'), findsOneWidget);
    expect(find.text('Your answer: Helium'), findsOneWidget);
    expect(find.text('Correct answer: Neon'), findsOneWidget);
    expect(find.text('Score: 0'), findsOneWidget);
  });

  testWidgets('a multiple-choice question with duplicate options is a failed call and can be retried', (tester) async {
    keys = [const AnswerKey.multipleChoice(0), const AnswerKey.multipleChoice(0)];
    answers = [
      const InferenceDone(
        text: '{"question": "q", "options": ["a", "b", "b", "d"]}',
        producedBy: ProducedBy.onDevice,
      ),
      const InferenceDone(text: _choice, producedBy: ProducedBy.onDevice),
    ];
    await pump(tester);

    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(button('Start round'), findsOneWidget);
    expect(find.text('Question 1 of 10'), findsOneWidget);
    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(find.text('Oxygen'), findsOneWidget);
  });

  testWidgets('a failed model call shows the error and the question can be started again', (tester) async {
    keys = [const AnswerKey.trueFalse(true), const AnswerKey.trueFalse(false)];
    answers = [const InferenceFailed(NetworkUnavailable()), const InferenceDone(text: _claim, producedBy: ProducedBy.cloud)];
    await pump(tester);

    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(find.text('No connection. Check your network and try again.'), findsOneWidget);
    expect(button('Start round'), findsOneWidget);
    expect(find.text('Question 1 of 10'), findsOneWidget);

    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(find.text('Water boils at 100 C at sea level.'), findsOneWidget);
    expect(jobs[1].prompt, contains('must be FALSE'));
  });

  testWidgets('the kill switch stops the call before the model', (tester) async {
    gameOn = false;
    keys = [const AnswerKey.trueFalse(true)];
    await pump(tester);
    await tester.tap(button('Start round'));
    await tester.pumpAndSettle();
    expect(jobs, isEmpty);
    expect(button('Start round'), findsOneWidget);
  });

  test('a round over the size limit loses its free text before it is refused', () async {
    final long = 'x' * 1500;
    final claims = [
      for (var i = 0; i < kClaimsPerRound; i++)
        GameClaim(
          mode: GameMode.tutorAsks,
          text: long,
          tutorAnswer: null,
          truth: true,
          studentSaysTrue: true,
          reason: null,
          actualAnswer: null,
          explanation: long,
          outcome: ClaimOutcome.correctAnswer,
          delta: 5,
        ),
    ];
    final controller = CompanionController(
      run: (job, {CostConfirmation? confirm}) async => throw StateError('no call'),
      repository: repo,
      flag: (_) => true,
      maxResultBytes: () => 20480,
      uid: () => 'u1',
      log: (_) {},
    );
    final r = await controller.saveGameRound(
      GameRound(mode: GameMode.tutorAsks, score: 50, claims: claims),
      workspaceId: 'w1',
      producedBy: ProducedBy.onDevice,
    );
    expect(r, isA<CompanionCompleted>());
    expect(repo.saved.single.output.length, lessThan(20480));
    expect(parseGameRound(repo.saved.single.output)!.claims, hasLength(kClaimsPerRound));
  });
}
