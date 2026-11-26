import 'dart:math';

import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart' show kQuizOptionCount;
import 'package:dwino_ai/features/companion/game/game_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _options = ['a', 'b', 'c', 'd'];

const _modelCallPhases = {GamePhase.awaitingTutorQuestion, GamePhase.awaitingTutorAnswer, GamePhase.awaitingValidation};

int _deltaFor(GameScores s, ClaimOutcome o) => switch (o) {
  ClaimOutcome.correctAnswer => s.correctAnswerToTutor,
  ClaimOutcome.wrongAnswer => s.wrongAnswerToTutor,
  ClaimOutcome.flaggedFalse => s.flagFalse,
  ClaimOutcome.flaggedFalseWithReason => s.flagFalseWithReason,
  ClaimOutcome.confirmedTrue => s.confirmTrue,
  ClaimOutcome.wrongJudgement => s.wrongJudgement,
};

GameScores _scoresFrom(Random r, {required bool useDefaults}) {
  if (useDefaults) return kDefaultGameScores;
  int d() => r.nextInt(61) - 30;
  return GameScores(
    flagFalse: d(),
    flagFalseWithReason: d(),
    confirmTrue: d(),
    wrongJudgement: d(),
    wrongAnswerToTutor: d(),
    correctAnswerToTutor: d(),
  );
}

/// Plays [claims] random claims, switching round kind at random after each finished round, and checks the invariants
/// after every transition. Returns the number of claims finished.
int _play(int seed, {required bool useDefaults, required int claims, bool negativeHeavy = false}) {
  final r = Random(seed);
  final scores = _scoresFrom(r, useDefaults: useDefaults);
  var g = TrueFalseGame.start(mode: r.nextBool() ? GameMode.tutorAsks : GameMode.studentAsks, scores: scores);
  var expectedScore = 0;
  var finished = 0;

  void check(TrueFalseGame next, {AnswerKey? sealed}) {
    expect(next.score, greaterThanOrEqualTo(0));
    expect(next.recentClaims.length, lessThanOrEqualTo(kMaxRecentClaims));
    expect(next.claimsInRound, lessThanOrEqualTo(kClaimsPerRound));
    expect(next.roundOver, next.claimsInRound == kClaimsPerRound);
    if (_modelCallPhases.contains(next.phase)) {
      // The correct answer is already sealed whenever a model call is possible.
      expect(next.pending, isNotNull);
      if (sealed != null) expect(next.pending!.key, sealed);
    }
    if (sealed != null && next.pending != null) expect(next.pending!.key, sealed);
  }

  void finishCheck(TrueFalseGame before, TrueFalseGame after, AnswerKey key) {
    final c = after.history.last;
    expect(after.history.length, before.history.length + 1);
    expect(c.type, key.type);
    expect(c.truth, key.truth, reason: 'sealed truth changed');
    expect(c.correctIndex, key.correctIndex, reason: 'sealed option index changed');
    if (c.type == GameQuestionType.multipleChoice) {
      // The outcome follows the sealed index and the Student's choice, nothing else.
      expect(c.outcome, c.studentChoice == key.correctIndex ? ClaimOutcome.correctAnswer : ClaimOutcome.wrongAnswer);
    }
    expect(c.delta, _deltaFor(scores, c.outcome));
    expectedScore = max(0, expectedScore + c.delta);
    expect(after.score, expectedScore);
    expect(after.claimsInRound, before.claimsInRound + 1);
    expect(after.pending, isNull);
    finished++;
  }

  while (finished < claims) {
    if (g.roundOver) {
      g = g.startRound(r.nextBool() ? GameMode.tutorAsks : GameMode.studentAsks);
      expect(g.claimsInRound, 0);
      expect(g.phase, GamePhase.ready);
      continue;
    }
    final truth = negativeHeavy ? false : r.nextBool();
    final before = g;
    if (g.mode == GameMode.tutorAsks) {
      final key = r.nextBool()
          ? AnswerKey.trueFalse(truth)
          : AnswerKey.multipleChoice(r.nextInt(kQuizOptionCount));
      var s = g.sealTutorQuestion(key);
      expect(s.phase, GamePhase.awaitingTutorQuestion);
      check(s, sealed: key);
      s = s.receiveTutorQuestion(question: 'question ${r.nextInt(1000)}', options: _options);
      check(s, sealed: key);
      s = key.type == GameQuestionType.trueFalse
          ? s.answerTutorTrueFalse(r.nextBool())
          : s.answerTutorChoice(r.nextInt(kQuizOptionCount));
      check(s);
      finishCheck(before, s, key);
      g = s;
    } else {
      final key = AnswerKey.trueFalse(truth);
      var s = g.askQuestion(question: 'question ${r.nextInt(1000)}', truth: truth);
      expect(s.phase, GamePhase.awaitingTutorAnswer);
      check(s, sealed: key);
      s = s.receiveTutorAnswer(answer: 'answer');
      check(s, sealed: key);
      final withReason = r.nextBool();
      s = s.judge(
        saysTrue: r.nextBool(),
        reason: withReason ? 'because' : null,
        actualAnswer: r.nextBool() ? 'actual' : null,
      );
      check(s, sealed: key);
      if (s.needsValidation) {
        expect(s.phase, GamePhase.awaitingValidation);
        s = s.completeValidation(reasonValid: r.nextBool());
      }
      check(s);
      finishCheck(before, s, key);
      g = s;
    }
  }
  return finished;
}

void main() {
  // Feature: dwino-ai-platform, Property 37: True_False_Game scoring and sealing (truth values and correct option indexes)
  // **Validates: Requirements 42**
  final seed = integer(min: 0, max: 1 << 30);

  property('Property 37: every delta matches the GameScores in use (random configs) and the score never drops below zero', () {
    forAll(combine2(seed, integer(min: 1, max: 60)), (v) {
      final (s, n) = v;
      _play(s, useDefaults: false, claims: n);
    });
  });

  property('Property 37: default scores apply the default deltas', () {
    forAll(combine2(seed, integer(min: 1, max: 60)), (v) {
      final (s, n) = v;
      _play(s, useDefaults: true, claims: n);
    });
  });

  property('Property 37: wrong-heavy play (all false truths) keeps the score at or above zero', () {
    forAll(combine2(seed, integer(min: 1, max: 60)), (v) {
      final (s, n) = v;
      _play(s, useDefaults: true, claims: n, negativeHeavy: true);
    });
  });

  property('Property 37: a round ends at exactly 10 claims and only startRound continues', () {
    forAll(combine2(seed, constantFrom(GameMode.values)), (v) {
      final (s, mode) = v;
      final r = Random(s);
      var g = TrueFalseGame.start(mode: mode);
      for (var i = 0; i < kClaimsPerRound; i++) {
        expect(g.roundOver, isFalse);
        if (mode == GameMode.tutorAsks) {
          g = g
              .sealTutorQuestion(AnswerKey.trueFalse(r.nextBool()))
              .receiveTutorQuestion(question: 'c')
              .answerTutorTrueFalse(r.nextBool());
        } else {
          g = g.askQuestion(question: 'q', truth: r.nextBool()).receiveTutorAnswer(answer: 'a').judge(saysTrue: true);
        }
        expect(g.claimsInRound, i + 1);
        expect(g.recentClaims.length, min(i + 1, kMaxRecentClaims));
      }
      expect(g.roundOver, isTrue);
      expect(() => g.sealTutorQuestion(const AnswerKey.trueFalse(true)), throwsStateError);
      expect(() => g.askQuestion(question: 'q', truth: true), throwsStateError);
      final next = g.startRound(mode);
      expect(next.claimsInRound, 0);
      expect(next.score, g.score);
      expect(next.history.length, kClaimsPerRound);
    });
  });

  property('Property 37: the sealed answer cannot be re-sealed or changed once pending', () {
    forAll(combine2(boolean(), integer(min: 0, max: kQuizOptionCount - 1)), (v) {
      final (truth, index) = v;
      final t = TrueFalseGame.start().sealTutorQuestion(AnswerKey.trueFalse(truth));
      expect(() => t.sealTutorQuestion(AnswerKey.trueFalse(!truth)), throwsStateError);
      expect(() => t.answerTutorTrueFalse(true), throwsStateError);
      final m = TrueFalseGame.start().sealTutorQuestion(AnswerKey.multipleChoice(index));
      expect(() => m.sealTutorQuestion(AnswerKey.multipleChoice((index + 1) % kQuizOptionCount)), throwsStateError);
      expect(() => m.answerTutorChoice(index), throwsStateError);
      expect(m.pending!.correctIndex, index);
      final asked = m.receiveTutorQuestion(question: 'q', options: _options);
      expect(asked.pending!.correctIndex, index);
      final q = TrueFalseGame.start(mode: GameMode.studentAsks).askQuestion(question: 'q', truth: truth);
      expect(() => q.askQuestion(question: 'q', truth: !truth), throwsStateError);
      expect(() => q.judge(saysTrue: true), throwsStateError);
      expect(q.pending!.truth, truth);
    });
  });
}
