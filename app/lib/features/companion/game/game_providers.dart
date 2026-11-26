// Inputs of the True_False_Game screen: the score deltas of Remote_Config and the source of the sealed truth values.
import 'dart:math';

import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart' show kQuizOptionCount;
import 'package:dwino_ai/features/companion/game/game_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/features/companion/game/game_providers.g.dart';

/// The score deltas of `thresholds.game`. Remote_Config always has a value (in-app defaults), so there is no loading
/// state; a game keeps the deltas it started with.
@riverpod
GameScores gameScores(Ref ref) => ref.watch(thresholdsConfigProvider).game;

/// Where the app draws what it seals before a model call: the kind and correct answer of a Tutor question, and the
/// truth value of a Tutor answer. Tests override [gameDrawProvider] to control it.
abstract interface class GameDraw {
  /// The kind of the next Tutor question (true/false or multiple choice, mixed at random) with its correct answer.
  AnswerKey tutorKey();

  /// The truth value the Tutor's answer to a Student question must follow.
  bool studentTruth();
}

class RandomGameDraw implements GameDraw {
  final Random _random;
  RandomGameDraw([Random? random]) : _random = random ?? Random();

  @override
  AnswerKey tutorKey() => _random.nextBool()
      ? AnswerKey.trueFalse(_random.nextBool())
      : AnswerKey.multipleChoice(_random.nextInt(kQuizOptionCount));

  @override
  bool studentTruth() => _random.nextBool();
}

@Riverpod(keepAlive: true)
GameDraw gameDraw(Ref ref) => RandomGameDraw();
