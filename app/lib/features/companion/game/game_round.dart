// The stored form of a finished True_False_Game round (Requirement 42.9). Pure Dart.
//
// A round is one `CompanionResult` document: the kind of round, the score after it and its items. An item stores its
// question type, options and the Student's choice. Rounds stored before multiple choice existed (a claim with a
// true/false answer, no `type`) still read as true/false items. The stored output
// is limited to the Companion_Tool result size, so [GameRound.shrunk] cuts the free text of a round that is too big.
import 'dart:convert';

import 'package:dwino_ai/features/companion/game/game_state.dart';

/// A finished round: the claims of one kind and the score of the game after them.
class GameRound {
  final GameMode mode;
  final int score;
  final List<GameClaim> claims;
  const GameRound({required this.mode, required this.score, required this.claims});

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'score': score,
    'claims': [for (final c in claims) _claimToJson(c)],
  };

  String encode() => jsonEncode(toJson());

  /// The sum of the deltas of the claims, before the floor of zero.
  int get delta => claims.fold(0, (sum, c) => sum + c.delta);

  /// A smaller copy. Level 1 cuts every free text to 160 characters, level 2 also drops the explanations and the
  /// Student's reasons. The claims, the truth values and the scores stay.
  GameRound shrunk(int level) {
    String cut(String s) => s.length <= 160 ? s : '${s.substring(0, 159)}…';
    return GameRound(
      mode: mode,
      score: score,
      claims: [
        for (final c in claims)
          GameClaim(
            mode: c.mode,
            type: c.type,
            text: cut(c.text),
            options: [for (final o in c.options) cut(o)],
            tutorAnswer: c.tutorAnswer == null ? null : cut(c.tutorAnswer!),
            truth: c.truth,
            correctIndex: c.correctIndex,
            studentSaysTrue: c.studentSaysTrue,
            studentChoice: c.studentChoice,
            reason: level >= 2 || c.reason == null ? null : cut(c.reason!),
            actualAnswer: level >= 2 || c.actualAnswer == null ? null : cut(c.actualAnswer!),
            explanation: level >= 2 ? '' : cut(c.explanation),
            outcome: c.outcome,
            delta: c.delta,
          ),
      ],
    );
  }
}

Map<String, Object?> _claimToJson(GameClaim c) => {
  'mode': c.mode.name,
  'type': c.type.name,
  'text': c.text,
  if (c.options.isNotEmpty) 'options': c.options,
  'tutorAnswer': ?c.tutorAnswer,
  'truth': ?c.truth,
  'correctIndex': ?c.correctIndex,
  'studentSaysTrue': ?c.studentSaysTrue,
  'studentChoice': ?c.studentChoice,
  'reason': ?c.reason,
  'actualAnswer': ?c.actualAnswer,
  'explanation': c.explanation,
  'outcome': c.outcome.name,
  'delta': c.delta,
};

T? _byName<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

GameClaim? _claimFromJson(Object? raw) {
  if (raw is! Map) return null;
  final mode = _byName(GameMode.values, raw['mode']);
  final outcome = _byName(ClaimOutcome.values, raw['outcome']);
  // A round stored in the old shape has no type: it is a true/false item.
  final type = raw.containsKey('type') ? _byName(GameQuestionType.values, raw['type']) : GameQuestionType.trueFalse;
  final text = raw['text'];
  final delta = raw['delta'];
  if (mode == null || outcome == null || type == null || text is! String || delta is! int) return null;
  String? opt(String key) => raw[key] is String ? raw[key] as String : null;

  bool? truth;
  bool? says;
  int? correctIndex;
  int? choice;
  var options = const <String>[];
  if (type == GameQuestionType.trueFalse) {
    if (raw['truth'] is! bool || raw['studentSaysTrue'] is! bool) return null;
    truth = raw['truth'] as bool;
    says = raw['studentSaysTrue'] as bool;
  } else {
    final rawOptions = raw['options'];
    if (mode != GameMode.tutorAsks ||
        rawOptions is! List ||
        rawOptions.isEmpty ||
        rawOptions.any((o) => o is! String) ||
        raw['correctIndex'] is! int ||
        raw['studentChoice'] is! int) {
      return null;
    }
    options = rawOptions.cast<String>().toList();
    correctIndex = raw['correctIndex'] as int;
    choice = raw['studentChoice'] as int;
    if (correctIndex < 0 || correctIndex >= options.length || choice < 0 || choice >= options.length) return null;
  }
  return GameClaim(
    mode: mode,
    type: type,
    text: text,
    options: options,
    tutorAnswer: opt('tutorAnswer'),
    truth: truth,
    correctIndex: correctIndex,
    studentSaysTrue: says,
    studentChoice: choice,
    reason: opt('reason'),
    actualAnswer: opt('actualAnswer'),
    explanation: opt('explanation') ?? '',
    outcome: outcome,
    delta: delta,
  );
}

/// Reads a stored round. Null when the text is not a round of this version (for example a newer schema).
GameRound? parseGameRound(String stored) {
  try {
    final o = jsonDecode(stored);
    if (o is! Map) return null;
    final mode = _byName(GameMode.values, o['mode']);
    final score = o['score'];
    final raw = o['claims'];
    if (mode == null || score is! int || raw is! List) return null;
    final claims = [for (final r in raw) _claimFromJson(r)];
    if (claims.isEmpty || claims.contains(null)) return null;
    return GameRound(mode: mode, score: score, claims: claims.cast<GameClaim>());
  } on FormatException {
    return null;
  }
}
