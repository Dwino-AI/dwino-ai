import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/cost_estimator.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/config_fixtures.dart';

void main() {
  final pricing = defaultSettings.pricing;
  final llm = pricing.models['gemini-4-hydrogen']!;
  final tts = pricing.models['gemini-3.8-flash-lite-tts']!;
  final estimator = CostEstimator(pricing.tokenRatios); // 263 video, 32 audio, 258 per tile, 4 chars per token

  AiRequest request(List<PromptPart> parts, {String? system}) => AiRequest(
    role: ModelRole.tutorLlm,
    turns: [PromptTurn.user(parts)],
    systemInstruction: system,
    workspaceId: 'p-u1',
    actorId: 'u1',
    reason: LedgerReason.tutorTurn,
  );

  test('estimates input tokens by modality from the ratios', () {
    final r = request([
      const TextPart('abcdefgh'), // 8 chars -> 2 tokens
      ImagePart(Uint8List(1), mimeType: 'image/png', tiles: 2), // 516
      AudioPart(Uint8List(1), mimeType: 'audio/wav', duration: const Duration(milliseconds: 1500)), // 48
      VideoPart(Uint8List(1), mimeType: 'video/mp4', duration: const Duration(seconds: 2)), // 526
    ], system: 'abcd'); // + 1 token
    final usage = estimator.estimateInput(r, llm);
    expect(usage[RateKind.textIn], 3);
    expect(usage[RateKind.imageIn], 516);
    expect(usage[RateKind.audioIn], 48);
    expect(usage[RateKind.videoIn], 526);
  });

  test('per-character prices count characters', () {
    final usage = estimator.estimateInput(request([const TextPart('hello world')]), tts);
    expect(usage[RateKind.textIn], 11);
  });

  test('the maximum cost covers the input and the output limit with the margin', () {
    final model = defaultSettings.models.roles[ModelRole.tutorLlm]!;
    final r = request([TextPart('x' * 4000)]); // 1000 tokens
    final max = estimator.maxCost(r, model, llm, defaultSettings.credits);
    // input 1000 × 1.5 + output maxOutputTokens × 7.5 per million (the default prices), plus 20 %, capped.
    final expected =
        (((1000 * 1500000 + 999999) ~/ 1000000 + (model.maxOutputTokens * 7500000 + 999999) ~/ 1000000) * 120 + 99) ~/
        100;
    expect(max, expected.clamp(0, defaultSettings.credits.maxReservationMicro));
  });

  test('billed usage removes cached tokens from the prompt and converts audio tokens for per-second prices', () {
    const usage = ModelUsage(
      prompt: {Modality.text: 1000, Modality.image: 258},
      cached: {Modality.text: 400},
      candidates: {Modality.text: 50, Modality.audio: 64},
      thoughts: 10,
    );
    final billed = estimator.billedUsage(usage, llm, inputCharacters: 0);
    expect(billed[RateKind.textIn], 600);
    expect(billed[RateKind.cachedIn], 400);
    expect(billed[RateKind.imageIn], 258);
    expect(billed[RateKind.textOut], 50);
    expect(billed[RateKind.audioOut], 64); // tokens for a per-token price
    expect(billed[RateKind.reasoningOut], 10);
    final speech = estimator.billedUsage(usage, tts, inputCharacters: 123);
    expect(speech[RateKind.textIn], 123); // characters
    expect(speech[RateKind.audioOut], 2000); // 64 tokens / 32 per second = 2 s = 2000 ms
  });
}
