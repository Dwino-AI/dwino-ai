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

  test('the sentinel reply parses as ignore', () async {
    final g = _Gateway([_ok(kIgnoreTurnSentinel)]);
    final result = await _client(g).send(_prompt, bundle: g) as TutorReplied;
    expect(result.reply, isA<IgnoreReply>());
  });

  test('transcription uses its own role and reason and reads the fenced block', () async {
    final g = _Gateway([_ok('noise\n```transcript\nthe student said hi\n```')]);
    final text = await _client(g).transcribe(
      VideoPart(Uint8List(3), mimeType: 'video/mp4', duration: const Duration(seconds: 3)),
      bundle: g,
    );
    expect(text, 'the student said hi');
    expect(g.requests.single.role, ModelRole.transcriptionLlm);
    expect(g.requests.single.reason, LedgerReason.transcription);
  });

  test('a failed transcription gives null', () async {
    final g = _Gateway([const AiFailure(ServerError())]);
    final text = await _client(g).transcribe(
      VideoPart(Uint8List(3), mimeType: 'video/mp4', duration: const Duration(seconds: 3)),
      bundle: g,
    );
    expect(text, isNull);
  });

  test('parseTranscript falls back to the whole answer without a fence', () {
    expect(parseTranscript('  plain  '), 'plain');
    expect(parseTranscript('   '), isNull);
  });
}
