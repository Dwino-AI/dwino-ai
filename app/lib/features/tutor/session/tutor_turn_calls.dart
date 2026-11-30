// ignore_for_file: prefer_initializing_formals
// The model calls of one Tutor turn: its Turn_Bundle (design "Turn_Bundle"). The session controller opens one per
// turn, makes every call of the turn through it (the Tutor call, the search follow-up, the background transcription
// and, through `CloudSpeech`, the speech chunks) and closes it once, which settles the whole turn as one debit.
import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart' show HybridCancelToken;
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_prompt.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';

abstract interface class TutorTurnCalls {
  /// The bundle, for the cloud speech of the turn. Null for fakes.
  AiBundle? get bundle;

  /// [onThought] gets the heading of each thought summary while the model reasons.
  Future<TutorResult> send(TutorPrompt prompt, {void Function(String heading)? onThought});
  /// Transcribes [turns] in one request. The transcripts that were made, by sequence number.
  Future<Map<int, String>> transcribeBatch(List<TurnToTranscribe> turns);

  /// Stops the request of the turn that is in flight. The turn then fails with `Cancelled` and nothing is charged.
  void cancel();

  /// Ends the turn's bundle and settles it. Safe to call more than once.
  Future<void> close();
}

class BundleTutorCalls implements TutorTurnCalls {
  final TutorClient _client;
  final AiBundle _bundle;
  final CostConfirmation? _confirm;
  final HybridCancelToken _cancel = HybridCancelToken();

  BundleTutorCalls(this._client, this._bundle, {CostConfirmation? confirm}) : _confirm = confirm;

  @override
  AiBundle get bundle => _bundle;

  @override
  Future<TutorResult> send(TutorPrompt prompt, {void Function(String heading)? onThought}) =>
      _client.send(prompt, bundle: _bundle, confirm: _confirm, cancel: _cancel, onThought: onThought);

  @override
  void cancel() => _cancel.cancel();

  @override
  Future<Map<int, String>> transcribeBatch(List<TurnToTranscribe> turns) =>
      _client.transcribeBatch(turns, bundle: _bundle);

  @override
  Future<void> close() async {
    await _bundle.close();
  }
}
