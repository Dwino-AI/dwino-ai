import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_gateway.dart';
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/transcription_prompt.dart';
import 'package:dwino_ai/features/tutor/ai/tutor_client.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

class _Gateway implements AiBundle {
  final List<AiOutcome> script;
  final requests = <AiRequest>[];
  _Gateway(this.script);

  @override
  Future<AiOutcome> generate(AiRequest request, {CostConfirmation? confirm}) async {
    requests.add(request);
    return script[requests.length - 1];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AiSuccess _ok(String text) => AiSuccess(
  ModelResponse(text: text, modelId: 'm', servedRole: ModelRole.tutorLlm, usage: const ModelUsage()),
  requestId: 'r',
  maxCostMicro: 1,
  settlement: Future.value(),
);

TutorClient _client(_Gateway g) => TutorClient(workspaceId: 'p-u', actorId: 'u', sessionId: 's', sleep: (_) async {});

const _prompt = TutorPrompt(systemInstruction: 'sys', turns: [], tools: []);

void main() {
  test('a timeout is retried and the retry can succeed', () async {
    final g = _Gateway([const AiFailure(Timeout()), _ok('Hello there.')]);
    final result = await _client(g).send(_prompt, bundle: g);
    expect(result, isA<TutorReplied>());
    expect(g.requests, hasLength(2));
    expect(g.requests.first.role, ModelRole.tutorLlm);
    expect(g.requests.first.reason, LedgerReason.tutorTurn);
  });

  test('after three attempts the failure is reported', () async {
    final g = _Gateway([
      const AiFailure(ServerError()),
      const AiFailure(ServerError()),
      const AiFailure(ServerError()),
    ]);
    final result = await _client(g).send(_prompt, bundle: g);
    expect(result, isA<TutorFailed>());
    expect(g.requests, hasLength(3));
  });

  test('insufficient credits is not retried and keeps the amounts', () async {
    final g = _Gateway([
      const AiFailure(InsufficientCredits(requiredMicro: 5, availableMicro: 2), requiredMicro: 5, availableMicro: 2),
    ]);
    final result = await _client(g).send(_prompt, bundle: g) as TutorFailed;
    expect(g.requests, hasLength(1));
    expect(result.requiredMicro, 5);
  });

  test('a cancelled request is not retried and fails with Cancelled', () async {
    final g = _Gateway([const AiFailure(Cancelled())]);
    final result = await _client(g).send(_prompt, bundle: g) as TutorFailed;
    expect(result.error, isA<Cancelled>());
    expect(g.requests, hasLength(1));
  });
  test('the sentinel reply parses as ignore', () async {
    final g = _Gateway([_ok(kIgnoreTurnSentinel)]);
    final result = await _client(g).send(_prompt, bundle: g) as TutorReplied;
    expect(result.reply, isA<IgnoreReply>());
  });

  test('a batch transcription is one call of its own role and reason and reads the JSON answer', () async {
    final g = _Gateway([_ok('{"transcripts": [{"seq": 3, "transcript": "hi"}, {"seq": "5", "transcript": " bye "}]}')]);
    final turns = [
      for (final seq in [3, 5]) TurnToTranscribe(seq, VideoPart(Uint8List(3), mimeType: 'video/mp4', duration: const Duration(seconds: 3))),
    ];
    final made = await _client(g).transcribeBatch(turns, bundle: g);
    expect(made, {3: 'hi', 5: 'bye'});
    expect(g.requests, hasLength(1));
    expect(g.requests.single.role, ModelRole.transcriptionLlm);
    expect(g.requests.single.reason, LedgerReason.transcription);
    expect(g.requests.single.responseSchema, isNotNull);
  });
  test('a failed transcription gives nothing', () async {
    final g = _Gateway([const AiFailure(ServerError())]);
    final made = await _client(g).transcribeBatch([
      TurnToTranscribe(1, VideoPart(Uint8List(3), mimeType: 'video/mp4', duration: const Duration(seconds: 3))),
    ], bundle: g);
    expect(made, isEmpty);
  });
  test('parseBatchTranscripts skips malformed and empty items and reads a fenced answer', () {
    expect(parseBatchTranscripts('```json\n{"transcripts": [{"seq": 1, "transcript": "a"}, {"seq": 2}, {"seq": 3, "transcript": " "}]}\n```'), {1: 'a'});
    expect(parseBatchTranscripts('not json'), isEmpty);
  });
}
