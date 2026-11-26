// ignore_for_file: prefer_initializing_formals
// The model calls of one Tutor turn: its Turn_Bundle (design "Turn_Bundle"). The session controller opens one per
// turn, makes every call of the turn through it (the Tutor call, the search follow-up, the background transcription
// and, through `CloudSpeech`, the speech chunks) and closes it once, which settles the whole turn as one debit.
import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';

abstract interface class TutorTurnCalls {
  /// The bundle, for the cloud speech of the turn. Null for fakes.
  AiBundle? get bundle;

  Future<TutorResult> send(TutorPrompt prompt);
  Future<String?> transcribe(VideoPart video, {List<PromptPart> attachments = const []});

  /// Ends the turn's bundle and settles it. Safe to call more than once.
  Future<void> close();
}

class BundleTutorCalls implements TutorTurnCalls {
  final TutorClient _client;
  final AiBundle _bundle;
  final CostConfirmation? _confirm;

  BundleTutorCalls(this._client, this._bundle, {CostConfirmation? confirm}) : _confirm = confirm;

  @override
  AiBundle get bundle => _bundle;

  @override
  Future<TutorResult> send(TutorPrompt prompt) => _client.send(prompt, bundle: _bundle, confirm: _confirm);

  @override
  Future<String?> transcribe(VideoPart video, {List<PromptPart> attachments = const []}) =>
      _client.transcribe(video, bundle: _bundle, attachments: attachments);

  @override
  Future<void> close() async {
    await _bundle.close();
  }
}
