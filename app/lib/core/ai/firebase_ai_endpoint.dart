import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart' as ai;
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:http/http.dart' as http show ClientException;

/// Firebase AI Logic (Gemini Developer API) with limited-use App Check tokens, so a captured token cannot be
/// replayed (design: Security and privacy).
class FirebaseAiEndpoint implements ModelEndpoint {
  final FirebaseAI _ai;
  FirebaseAiEndpoint([FirebaseAI? ai]) : _ai = ai ?? FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true);

  GenerativeModel _model(ModelEntry entry, ai.AiRequest request) => _ai.generativeModel(
    model: entry.modelId,
    systemInstruction: request.systemInstruction == null ? null : Content.system(request.systemInstruction!),
    generationConfig: GenerationConfig(
      maxOutputTokens: entry.maxOutputTokens,
      responseMimeType: request.responseSchema == null ? null : 'application/json',
      responseJsonSchema: request.responseSchema,
    ),
  );

  static List<Content> contents(ai.AiRequest request) => [
    for (final turn in request.turns)
      Content(turn.fromModel ? 'model' : 'user', [
        for (final part in turn.parts)
          switch (part) {
            ai.TextPart(:final text) => TextPart(text),
            ai.ImagePart(:final bytes, :final mimeType) => InlineDataPart(mimeType, bytes),
            ai.AudioPart(:final bytes, :final mimeType) => InlineDataPart(mimeType, bytes),
            ai.VideoPart(:final bytes, :final mimeType) => InlineDataPart(mimeType, bytes),
          },
      ]),
  ];

  @override
  Future<ai.ModelResponse> generate(ModelEntry entry, ModelRole role, ai.AiRequest request) async {
    try {
      final response = await _model(
        entry,
        request,
      ).generateContent(contents(request)).timeout(Duration(milliseconds: entry.timeoutMs));
      return ai.ModelResponse(
        text: response.text ?? '',
        modelId: entry.modelId,
        servedRole: role,
        usage: usageOf(response.usageMetadata),
        audio: _audio(response),
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Stream<ai.ModelChunk> generateStream(ModelEntry entry, ModelRole role, ai.AiRequest request) async* {
    final stream = _model(entry, request).generateContentStream(contents(request));
    try {
      // The timeout applies to the gap between chunks, so a long reply that keeps streaming is not cut off.
      await for (final chunk in stream.timeout(Duration(milliseconds: entry.timeoutMs))) {
        final usage = chunk.usageMetadata;
        yield ai.ModelChunk(text: chunk.text ?? '', usage: usage == null ? null : usageOf(usage), audio: _audio(chunk));
      }
    } catch (e) {
      throw mapError(e);
    }
  }

  static Uint8List? _audio(GenerateContentResponse r) =>
      r.inlineDataParts.where((p) => p.mimeType.startsWith('audio/')).firstOrNull?.bytes;

  /// The SDK does not export its modality type, so counts travel as (name, count) pairs.
  static Modality? _modality(String name) => switch (name) {
    'text' || 'document' => Modality.text,
    'image' => Modality.image,
    'audio' => Modality.audio,
    'video' => Modality.video,
    _ => null,
  };

  static Map<Modality, int> _byModality(Iterable<(String, int)>? details, {int? total}) {
    final out = <Modality, int>{};
    for (final (name, count) in details ?? const <(String, int)>[]) {
      final m = _modality(name) ?? Modality.text;
      out[m] = (out[m] ?? 0) + count;
    }
    // Without a breakdown the total is billed as text.
    final t = total ?? 0;
    if (out.isEmpty && t > 0) out[Modality.text] = t;
    return out;
  }

  /// The SDK usage as [ai.ModelUsage]. Tool-use prompt tokens are billed as input text.
  static ai.ModelUsage usageOf(UsageMetadata? m) {
    if (m == null) return const ai.ModelUsage();
    final prompt = _byModality(
      m.promptTokensDetails?.map((d) => (d.modality.name, d.tokenCount)),
      total: m.promptTokenCount,
    );
    final tool = m.toolUsePromptTokenCount ?? 0;
    if (tool > 0) prompt[Modality.text] = (prompt[Modality.text] ?? 0) + tool;
    return ai.ModelUsage(
      prompt: prompt,
      cached: _byModality(
        m.cacheTokensDetails?.map((d) => (d.modality.name, d.tokenCount)),
        total: m.cachedContentTokenCount,
      ),
      candidates: _byModality(
        m.candidatesTokensDetails?.map((d) => (d.modality.name, d.tokenCount)),
        total: m.candidatesTokenCount,
      ),
      thoughts: m.thoughtsTokenCount ?? 0,
    );
  }

  /// SDK and transport errors to categories. Messages are dropped; they can quote the prompt.
  static ModelCallException mapError(Object e) {
    if (e is ModelCallException) return e;
    if (e is TimeoutException) return const ModelCallException(Timeout(), countsAsFailure: true);
    if (e is QuotaExceeded) return const ModelCallException(RateLimited(), countsAsFailure: true);
    if (e is ServerException) {
      final m = e.message.toLowerCase();
      if (m.contains('not found') || m.contains('404') || m.contains('is not supported')) {
        return const ModelCallException(ModelUnavailable(), notFound: true);
      }
      if (m.contains('429') || m.contains('resource exhausted') || m.contains('rate')) {
        return const ModelCallException(RateLimited(), countsAsFailure: true);
      }
      if (m.contains('too large') || m.contains('payload') || m.contains('413')) {
        return const ModelCallException(PayloadTooLarge());
      }
      if (m.contains('app check') || m.contains('appcheck')) return const ModelCallException(ServerError());
      return const ModelCallException(ServerError(), countsAsFailure: true);
    }
    if (e is InvalidApiKey || e is ServiceApiNotEnabled || e is UnsupportedUserLocation) {
      return const ModelCallException(ModelUnavailable());
    }
    // The http package reports socket failures as ClientException on every platform.
    if (e is http.ClientException) return const ModelCallException(NetworkUnavailable());
    if (e is FirebaseException && e.code == 'unavailable') return const ModelCallException(NetworkUnavailable());
    return const ModelCallException(Unknown());
  }
}
