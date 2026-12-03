// The True_False_Game state machine (Requirement 42.8, design "True_False_Game state machine"). Pure Dart.
//
// An item is one question with its answer and a round is [kClaimsPerRound] items of one kind. In Tutor-asks an item is
// a true/false question or a multiple-choice question; in Student-asks it is the Student's question with the Tutor's
// answer. The correct answer of an item (the truth value, or the index of the correct option) is chosen by the app and
// sealed in the state before any model call is possible: the methods that wait for a model answer can only be reached
// from a state that already holds it. The model never reports a verdict; the app scores every item against the sealed
// answer. The score never falls below zero.
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart' show kQuizOptionCount;

/// Items in one round.
const int kClaimsPerRound = 10;

/// Recent items a prompt carries.
const int kMaxRecentClaims = 6;

/// The score deltas of `config_default.json` (design: flag a false answer +10, with a valid reason and the actual
/// answer +15, confirm a true answer +5, wrong judgement -5, wrong answer to the Tutor -5, correct answer +5). Used
/// until Remote_Config provides its own.
const GameScores kDefaultGameScores = GameScores(
  flagFalse: 10,
  flagFalseWithReason: 15,
  confirmTrue: 5,
  wrongJudgement: -5,
  wrongAnswerToTutor: -5,
  correctAnswerToTutor: 5,
);

enum GameMode { tutorAsks, studentAsks }

/// The kind of a Tutor-asks question. Student-asks items are always true/false judgements.
enum GameQuestionType { trueFalse, multipleChoice }

/// The correct answer the app seals before the model is called: the truth value of a true/false item, or the zero-based
/// index of the one correct option of a multiple-choice item.
class AnswerKey {
  final GameQuestionType type;
  final bool? truth;
  final int? correctIndex;

  const AnswerKey.trueFalse(bool this.truth) : type = GameQuestionType.trueFalse, correctIndex = null;

  const AnswerKey.multipleChoice(int this.correctIndex)
    : assert(correctIndex >= 0 && correctIndex < kQuizOptionCount),
      type = GameQuestionType.multipleChoice,
      truth = null;

  @override
  bool operator ==(Object other) =>
      other is AnswerKey && other.type == type && other.truth == truth && other.correctIndex == correctIndex;

  @override
  int get hashCode => Object.hash(type, truth, correctIndex);
}

enum GamePhase {
  /// Nothing is pending. The next claim can start.
  ready,

  /// Tutor-asks: the correct answer is sealed and the model is asked for a matching question.
  awaitingTutorQuestion,

  /// Tutor-asks: the question is shown and the Student answers.
  awaitingStudentAnswer,

  /// Student-asks: the question and the truth are sealed and the model is asked for an answer in line with it.
  awaitingTutorAnswer,

  /// Student-asks: the Tutor's answer is shown and the Student judges it.
  awaitingJudgement,

  /// Student-asks: the model checks the reason and the actual answer.
  awaitingValidation,

  /// The round has [kClaimsPerRound] items. Only [TrueFalseGame.startRound] is possible.
  roundOver,
}

enum ClaimOutcome {
  correctAnswer,
  wrongAnswer,
  flaggedFalse,
  flaggedFalseWithReason,
  confirmedTrue,
  wrongJudgement,
}

extension ClaimOutcomeGood on ClaimOutcome {
  /// Whether the Student was right.
  bool get isGood => switch (this) {
    ClaimOutcome.correctAnswer ||
    ClaimOutcome.flaggedFalse ||
    ClaimOutcome.flaggedFalseWithReason ||
    ClaimOutcome.confirmedTrue => true,
    ClaimOutcome.wrongAnswer || ClaimOutcome.wrongJudgement => false,
  };
}

/// A finished item.
class GameClaim {
  final GameMode mode;

  /// The kind of question. Always [GameQuestionType.trueFalse] in Student-asks.
  final GameQuestionType type;

  /// The Tutor's question (Tutor-asks) or the Student's question (Student-asks).
  final String text;

  /// The options of a multiple-choice question. Empty otherwise.
  final List<String> options;

  /// The Tutor's answer to the question. Null in Tutor-asks.
  final String? tutorAnswer;

  /// The sealed truth of a true/false question (Tutor-asks) or of the Tutor's answer (Student-asks). Null for a
  /// multiple-choice question.
  final bool? truth;

  /// The sealed index of the correct option of a multiple-choice question. Null otherwise.
  final int? correctIndex;

  /// What the Student said (true or false), for a true/false question or a judgement. Null for multiple choice.
  final bool? studentSaysTrue;

  /// The option the Student chose in a multiple-choice question. Null otherwise.
  final int? studentChoice;
  final String? reason;
  final String? actualAnswer;
  final String explanation;
  final ClaimOutcome outcome;

  /// The delta applied to the score, before the floor of zero.
  final int delta;

  const GameClaim({
    required this.mode,
    this.type = GameQuestionType.trueFalse,
    required this.text,
    this.options = const [],
    required this.tutorAnswer,
    required this.truth,
    this.correctIndex,
    required this.studentSaysTrue,
    this.studentChoice,
    required this.reason,
    required this.actualAnswer,
    required this.explanation,
    required this.outcome,
    required this.delta,
  });
}

/// The item in progress. [key] is the sealed correct answer.
class PendingClaim {
  final AnswerKey key;

  /// The Student's question (Student-asks).
  final String? question;

  /// The Tutor's question (Tutor-asks).
  final String? text;
  final List<String> options;
  final String? tutorAnswer;
  final String explanation;
  final bool? studentSaysTrue;
  final int? studentChoice;
  final String? reason;
  final String? actualAnswer;

  const PendingClaim({
    required this.key,
    this.question,
    this.text,
    this.options = const [],
    this.tutorAnswer,
    this.explanation = '',
    this.studentSaysTrue,
    this.studentChoice,
    this.reason,
    this.actualAnswer,
  });

  GameQuestionType get type => key.type;

  /// The sealed truth of a true/false item. Null for multiple choice.
  bool? get truth => key.truth;

  /// The sealed index of the correct option. Null for true/false.
  int? get correctIndex => key.correctIndex;

  PendingClaim copyWith({
    String? text,
    List<String>? options,
    String? tutorAnswer,
    String? explanation,
    bool? studentSaysTrue,
    int? studentChoice,
    String? reason,
    String? actualAnswer,
  }) => PendingClaim(
    key: key,
    question: question,
    text: text ?? this.text,
    options: options ?? this.options,
    tutorAnswer: tutorAnswer ?? this.tutorAnswer,
    explanation: explanation ?? this.explanation,
    studentSaysTrue: studentSaysTrue ?? this.studentSaysTrue,
    studentChoice: studentChoice ?? this.studentChoice,
    reason: reason ?? this.reason,
    actualAnswer: actualAnswer ?? this.actualAnswer,
  );
}

/// Whether [options] is a usable set of answer options: exactly [kQuizOptionCount], none blank, none equal to another
/// (ignoring case and surrounding spaces).
bool validOptions(List<String> options) {
  if (options.length != kQuizOptionCount) return false;
  final seen = <String>{};
  for (final o in options) {
    final t = o.trim().toLowerCase();
    if (t.isEmpty || !seen.add(t)) return false;
  }
  return true;
}

String? _clean(String? s) {
  final t = s?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Immutable game state. Each transition returns a new state and throws [StateError] when it is not allowed in the
/// current [phase].
class TrueFalseGame {
  final GameScores scores;
  final GameMode mode;
  final GamePhase phase;
  final int score;

  /// Every finished item, oldest first, over all rounds.
  final List<GameClaim> history;

  /// Items finished in the current round.
  final int claimsInRound;
  final PendingClaim? pending;

  const TrueFalseGame._({
    required this.scores,
    required this.mode,
    required this.phase,
    required this.score,
    required this.history,
    required this.claimsInRound,
    required this.pending,
  });

  /// A new game at the first item of a round of [mode].
  factory TrueFalseGame.start({GameMode mode = GameMode.tutorAsks, GameScores scores = kDefaultGameScores}) =>
      TrueFalseGame._(
        scores: scores,
        mode: mode,
        phase: GamePhase.ready,
        score: 0,
        history: const [],
        claimsInRound: 0,
        pending: null,
      );

  /// The items a prompt carries: the last [kMaxRecentClaims].
  List<GameClaim> get recentClaims =>
      history.length <= kMaxRecentClaims ? history : history.sublist(history.length - kMaxRecentClaims);

  bool get roundOver => phase == GamePhase.roundOver;

  /// Whether the model must check a reason and an actual answer before the claim is scored.
  bool get needsValidation => phase == GamePhase.awaitingValidation;

  TrueFalseGame _with({
    GameMode? mode,
    GamePhase? phase,
    int? score,
    List<GameClaim>? history,
    int? claimsInRound,
    PendingClaim? pending,
    bool clearPending = false,
  }) => TrueFalseGame._(
    scores: scores,
    mode: mode ?? this.mode,
    phase: phase ?? this.phase,
    score: score ?? this.score,
    history: history ?? this.history,
    claimsInRound: claimsInRound ?? this.claimsInRound,
    pending: clearPending ? null : (pending ?? this.pending),
  );

  void _need(GamePhase expected, String action) {
    if (phase != expected) throw StateError('$action is not allowed in phase ${phase.name}');
  }

  /// Starts the next round after [roundOver], or switches the kind of round while nothing is pending.
  TrueFalseGame startRound(GameMode newMode) {
    if (phase != GamePhase.roundOver && phase != GamePhase.ready) {
      throw StateError('startRound is not allowed in phase ${phase.name}');
    }
    if (phase == GamePhase.ready && claimsInRound != 0 && claimsInRound < kClaimsPerRound) {
      throw StateError('the round is not finished');
    }
    return _with(mode: newMode, phase: GamePhase.ready, claimsInRound: 0, clearPending: true);
  }

  /// Drops the item in progress without scoring it, for example after a failed model call.
  TrueFalseGame discardPending() {
    if (pending == null) return this;
    return _with(phase: GamePhase.ready, clearPending: true);
  }

  // ---- Tutor-asks ----

  /// Seals [key] (the correct answer of the next question) and moves to the model call that writes a question
  /// matching it.
  TrueFalseGame sealTutorQuestion(AnswerKey key) {
    _need(GamePhase.ready, 'sealTutorQuestion');
    if (mode != GameMode.tutorAsks) throw StateError('the round is not a Tutor-asks round');
    return _with(phase: GamePhase.awaitingTutorQuestion, pending: PendingClaim(key: key));
  }

  /// Receives the Tutor's question. A multiple-choice question needs exactly [kQuizOptionCount] options that are not
  /// blank and not duplicates; options of a true/false question are ignored.
  TrueFalseGame receiveTutorQuestion({
    required String question,
    List<String> options = const [],
    String explanation = '',
  }) {
    _need(GamePhase.awaitingTutorQuestion, 'receiveTutorQuestion');
    final text = _clean(question);
    if (text == null) throw ArgumentError.value(question, 'question', 'must not be empty');
    var kept = const <String>[];
    if (pending!.type == GameQuestionType.multipleChoice) {
      kept = [for (final o in options) o.trim()];
      if (!validOptions(kept)) throw ArgumentError.value(options, 'options', 'not a valid set of options');
    }
    return _with(
      phase: GamePhase.awaitingStudentAnswer,
      pending: pending!.copyWith(text: text, options: kept, explanation: explanation.trim()),
    );
  }

  /// The Student answers a true/false question. The app scores it against the sealed truth.
  TrueFalseGame answerTutorTrueFalse(bool saysTrue) {
    _need(GamePhase.awaitingStudentAnswer, 'answerTutorTrueFalse');
    final p = pending!;
    if (p.type != GameQuestionType.trueFalse) throw StateError('the question is not a true/false question');
    return _finishAnswer(p.copyWith(studentSaysTrue: saysTrue), saysTrue == p.truth);
  }

  /// The Student chooses an option of a multiple-choice question. The app scores it against the sealed index.
  TrueFalseGame answerTutorChoice(int index) {
    _need(GamePhase.awaitingStudentAnswer, 'answerTutorChoice');
    final p = pending!;
    if (p.type != GameQuestionType.multipleChoice) throw StateError('the question is not a multiple-choice question');
    if (index < 0 || index >= p.options.length) throw RangeError.index(index, p.options, 'index');
    return _finishAnswer(p.copyWith(studentChoice: index), index == p.correctIndex);
  }

  TrueFalseGame _finishAnswer(PendingClaim p, bool correct) => _finish(
    p,
    correct ? ClaimOutcome.correctAnswer : ClaimOutcome.wrongAnswer,
    correct ? scores.correctAnswerToTutor : scores.wrongAnswerToTutor,
  );

  // ---- Student-asks ----

  /// Seals [truth] together with the Student's [question] and moves to the model call that answers in line with it.
  TrueFalseGame askQuestion({required String question, required bool truth}) {
    _need(GamePhase.ready, 'askQuestion');
    if (mode != GameMode.studentAsks) throw StateError('the round is not a Student-asks round');
    final q = _clean(question);
    if (q == null) throw ArgumentError.value(question, 'question', 'must not be empty');
    return _with(
      phase: GamePhase.awaitingTutorAnswer,
      pending: PendingClaim(key: AnswerKey.trueFalse(truth), question: q),
    );
  }

  TrueFalseGame receiveTutorAnswer({required String answer, String explanation = ''}) {
    _need(GamePhase.awaitingTutorAnswer, 'receiveTutorAnswer');
    final a = _clean(answer);
    if (a == null) throw ArgumentError.value(answer, 'answer', 'must not be empty');
    return _with(
      phase: GamePhase.awaitingJudgement,
      pending: pending!.copyWith(tutorAnswer: a, explanation: explanation.trim()),
    );
  }

  /// The Student judges the Tutor's answer. A reason and an actual answer only count for a "false" judgement of an
  /// answer that is false; then the model validates them ([needsValidation]). Every other judgement is scored now.
  TrueFalseGame judge({required bool saysTrue, String? reason, String? actualAnswer}) {
    _need(GamePhase.awaitingJudgement, 'judge');
    final p = pending!;
    final r = _clean(reason);
    final a = _clean(actualAnswer);
    final judged = p.copyWith(studentSaysTrue: saysTrue, reason: r, actualAnswer: a);
    if (saysTrue) {
      return p.truth!
          ? _finish(judged, ClaimOutcome.confirmedTrue, scores.confirmTrue)
          : _finish(judged, ClaimOutcome.wrongJudgement, scores.wrongJudgement);
    }
    if (p.truth!) return _finish(judged, ClaimOutcome.wrongJudgement, scores.wrongJudgement);
    if (r != null && a != null) return _with(phase: GamePhase.awaitingValidation, pending: judged);
    return _finish(judged, ClaimOutcome.flaggedFalse, scores.flagFalse);
  }

  /// Applies the model's check of the reason and the actual answer. Use `false` when the check failed or could not run.
  TrueFalseGame completeValidation({required bool reasonValid}) {
    _need(GamePhase.awaitingValidation, 'completeValidation');
    return reasonValid
        ? _finish(pending!, ClaimOutcome.flaggedFalseWithReason, scores.flagFalseWithReason)
        : _finish(pending!, ClaimOutcome.flaggedFalse, scores.flagFalse);
  }

  TrueFalseGame _finish(PendingClaim p, ClaimOutcome outcome, int delta) {
    final claim = GameClaim(
      mode: mode,
      type: p.type,
      text: mode == GameMode.tutorAsks ? p.text! : p.question!,
      options: p.options,
      tutorAnswer: p.tutorAnswer,
      truth: p.truth,
      correctIndex: p.correctIndex,
      studentSaysTrue: p.studentSaysTrue,
      studentChoice: p.studentChoice,
      reason: p.reason,
      actualAnswer: p.actualAnswer,
      explanation: p.explanation,
      outcome: outcome,
      delta: delta,
    );
    final done = claimsInRound + 1;
    final next = score + delta;
    return _with(
      phase: done >= kClaimsPerRound ? GamePhase.roundOver : GamePhase.ready,
      score: next < 0 ? 0 : next,
      history: [...history, claim],
      claimsInRound: done,
      clearPending: true,
    );
  }
}
