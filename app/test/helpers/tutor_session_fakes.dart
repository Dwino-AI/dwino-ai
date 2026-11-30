import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show ModelRole;
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_prompt.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:dwino_ai/features/tutor/capture/turn_pipeline.dart';
import 'package:dwino_ai/features/tutor/session/tutor_turn_calls.dart';
import 'package:dwino_ai/features/tutor/voice/voice_turn_controller.dart';

class FakeMemory implements MemoryRepository {
  String? text;
  @override
  Future<StudentMemory?> get(String uid) async => text == null ? null : StudentMemory(text: text!);
  @override
  Stream<StudentMemory?> watch(String uid) => const Stream.empty();
  @override
  Future<void> save(String uid, String text) async => this.text = text;
  @override
  Future<void> clear(String uid) async => text = null;
}

class FakeVoice implements TurnVoiceDriver {
  final _signals = StreamController<TurnSignal>.broadcast();
  int done = 0;
  @override
  Stream<TurnSignal> get signals => _signals.stream;
  void emit(TurnSignal s) => _signals.add(s);
  @override
  void boardChanged() {}
  @override
  void sendStarted() {}
  @override
  void turnDone() => done++;
}

/// One scripted turn bundle.
class FakeCalls implements TutorTurnCalls {
  final List<TutorResult> script;
  final prompts = <TutorPrompt>[];
  bool closed = false;
  bool cancelled = false;
  FakeCalls(this.script);
  @override
  AiBundle? get bundle => null;
  @override
  Future<TutorResult> send(TutorPrompt prompt, {void Function(String heading)? onThought}) async {
    prompts.add(prompt);
    return script[prompts.length - 1];
  }

  final transcribed = <List<int>>[];
  @override
  Future<Map<int, String>> transcribeBatch(List<TurnToTranscribe> turns) async {
    transcribed.add([for (final t in turns) t.seq]);
    return {for (final t in turns) t.seq: 'said ${t.seq}'};
  }
  @override
  void cancel() => cancelled = true;
  @override
  Future<void> close() async => closed = true;
}

TutorReplied fakeReply(List<PromptPart> parts) => TutorReplied(
  reply: ReplyParser.parse(parts),
  response: ModelResponse(
    text: '',
    modelId: 'm',
    servedRole: ModelRole.tutorLlm,
    usage: const ModelUsage(),
    parts: parts,
  ),
  requestId: 'r',
  latencyMs: 5,
  settlement: Future.value(),
);

TurnReady readyTurn(int seq, {InterruptionContext? interruption}) => TurnReady(
  seq: seq,
  video: Uint8List(4),
  tier: EncoderTier.t0,
  durationMs: 2000,
  hasSpeech: true,
  extras: (uploads: const <UploadInfo>[], interruption: interruption),
  acked: Future.value(),
);
