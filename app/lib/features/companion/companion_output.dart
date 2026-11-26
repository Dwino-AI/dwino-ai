// The typed output of each Companion_Tool and the tolerant parsers that read it from model text.
//
// Models wrap JSON in code fences, add a sentence before it, use letters for the answer or leave out a field. The
// parsers accept what is usable, drop what is not, and return null when nothing usable is left.
import 'dart:convert';

import 'package:dwino_ai/core/ai/hybrid/hybrid_codec.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart';
import 'package:dwino_ai/features/companion/game/game_round.dart';

sealed class CompanionOutput {
  const CompanionOutput();

  Map<String, Object?> toJson();

  /// The text stored in `CompanionResult.output`.
  String encode() => jsonEncode(toJson());

  /// Reads a stored output. Null when the text is not a valid output of [tool] (for example a newer schema).
  static CompanionOutput? decode(CompanionTool tool, String stored) => switch (tool) {
    CompanionTool.summarize => parseSummary(stored),
    CompanionTool.translate => parseTranslation(stored),
    CompanionTool.quiz => parseQuiz(stored),
    CompanionTool.game => switch (parseGameRound(stored)) {
      final round? => GameRoundOutput(round),
      null => null,
    },
    CompanionTool.unknown => null,
  };
}

/// A finished True_False_Game round (Requirement 42.9).
final class GameRoundOutput extends CompanionOutput {
  final GameRound round;
  const GameRoundOutput(this.round);

  @override
  Map<String, Object?> toJson() => round.toJson();
}

final class SummaryOutput extends CompanionOutput {
  final String summary;
  const SummaryOutput(this.summary);

  @override
  Map<String, Object?> toJson() => {'summary': summary};
}

final class TranslationOutput extends CompanionOutput {
  final String translation;
  const TranslationOutput(this.translation);

  @override
  Map<String, Object?> toJson() => {'translation': translation};
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answerIndex;
  final String explanation;
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.explanation,
  });

  Map<String, Object?> toJson() => {
    'question': question,
    'options': options,
    'answerIndex': answerIndex,
    'explanation': explanation,
  };
}

final class QuizOutput extends CompanionOutput {
  final List<QuizQuestion> questions;
  const QuizOutput(this.questions);

  @override
  Map<String, Object?> toJson() => {'questions': [for (final q in questions) q.toJson()]};
}

Map<String, Object?>? _object(String text) {
  try {
    final decoded = jsonDecode(HybridCodec.jsonObjectText(text));
    return decoded is Map ? decoded.cast<String, Object?>() : null;
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

/// Cuts [text] after [maxWords] whitespace-separated words.
String limitWords(String text, int maxWords) {
  final words = text.trim().split(RegExp(r'\s+'));
  if (words.length <= maxWords) return text.trim();
  // Re-find the end of the last allowed word in the original text so line breaks survive.
  var seen = 0;
  for (final m in RegExp(r'\S+').allMatches(text)) {
    if (++seen == maxWords) return text.substring(0, m.end).trim();
  }
  return text.trim();
}

SummaryOutput? parseSummary(String text) {
  final s = _text(_object(text)?['summary']);
  return s == null ? null : SummaryOutput(limitWords(s, kSummaryMaxWords));
}

TranslationOutput? parseTranslation(String text) {
  final s = _text(_object(text)?['translation']);
  return s == null ? null : TranslationOutput(s);
}

/// The index an answer names: an integer, a numeric string, a letter (`B`) or the text of one option.
int? _answerIndex(Object? raw, List<String> options) {
  if (raw is int) return raw;
  if (raw is double && raw == raw.roundToDouble()) return raw.toInt();
  if (raw is! String) return null;
  final s = raw.trim();
  final n = int.tryParse(s);
  if (n != null) return n;
  if (s.length == 1) {
    final letter = s.toUpperCase().codeUnitAt(0) - 'A'.codeUnitAt(0);
    if (letter >= 0 && letter < options.length) return letter;
  }
  final byText = options.indexWhere((o) => o.toLowerCase() == s.toLowerCase());
  return byText >= 0 ? byText : null;
}

QuizQuestion? _question(Object? raw) {
  if (raw is! Map) return null;
  final q = _text(raw['question']);
  final rawOptions = raw['options'];
  if (q == null || rawOptions is! List) return null;
  final options = [for (final o in rawOptions) ?_text(o is num ? '$o' : o)];
  if (options.length != rawOptions.length || options.length < 2 || options.toSet().length != options.length) return null;
  final answer = _answerIndex(raw['answerIndex'] ?? raw['answer'], options);
  if (answer == null || answer < 0 || answer >= options.length) return null;
  return QuizQuestion(
    question: q,
    options: options,
    answerIndex: answer,
    explanation: _text(raw['explanation']) ?? '',
  );
}

/// The valid questions of a model answer, at most [maxQuestions]. Questions that are not valid are dropped.
QuizOutput? parseQuiz(String text, {int maxQuestions = kQuizMaxQuestions}) {
  final raw = _object(text)?['questions'];
  if (raw is! List) return null;
  final questions = <QuizQuestion>[
    for (final r in raw) ?_question(r),
  ].take(maxQuestions).toList();
  return questions.isEmpty ? null : QuizOutput(questions);
}
