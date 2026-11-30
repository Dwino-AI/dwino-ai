import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/abortable_client.dart';
import 'package:dwino_ai/core/ai/ai_types.dart' as ai;
import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/ai/thought_headings.dart';
import 'package:dwino_ai/core/config/app_config.dart' show AiBackend;
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:http/http.dart' as http show Client, ClientException;

/// Firebase AI Logic (Gemini Developer API in dev, Agent Platform elsewhere) with limited-use App Check tokens, so a captured token cannot be
/// replayed (design: Security and privacy).
class FirebaseAiEndpoint implements ModelEndpoint {
  final FirebaseAI _ai;
  FirebaseAiEndpoint([FirebaseAI? ai])
    : _ai = ai ?? forBackend(AiBackend.googleAi, 'global');

  /// The SDK entry point of [backend]; [location] is the Agent Platform location.
  static FirebaseAI forBackend(AiBackend backend, String location) =>
      switch (backend) {
        AiBackend.googleAi => FirebaseAI.googleAI(
          useLimitedUseAppCheckTokens: true,
        ),
        AiBackend.agentPlatform => FirebaseAI.agentPlatform(
          location: location,
          useLimitedUseAppCheckTokens: true,
        ),
      };

  GenerativeModel _model(
    ModelEntry entry,
    ai.AiRequest request, [
    http.Client? client,
  ]) => _ai.generativeModel(
    model: entry.modelId,
    httpClient: client,
    systemInstruction: request.systemInstruction == null
        ? null
        : Content.system(request.systemInstruction!),
    generationConfig: GenerationConfig(
      maxOutputTokens: entry.maxOutputTokens > 0 ? entry.maxOutputTokens : null,
      responseMimeType: request.responseSchema == null
          ? null
          : 'application/json',
      responseJsonSchema: request.responseSchema,
      // Only the Tutor reasons: the speech, transcription and summary calls stay fast and cheap.
      thinkingConfig: request.role == ModelRole.tutorLlm
          ? ThinkingConfig.withThinkingLevel(.low, includeThoughts: true)
          : null,
      responseModalities: request.audioOutput == null
          ? null
          : [ResponseModalities.audio],
      speechConfig: request.audioOutput == null
          ? null
          : SpeechConfig(
              voiceName: request.audioOutput!.voiceName,
              languageCode: request.audioOutput!.languageCode,
            ),
    ),
    tools: request.tools.isEmpty
        ? null
        : [
            Tool.functionDeclarations([
              for (final t in request.tools) declaration(t),
            ]),
          ],
  );

  /// A pure [ai.ToolDeclaration] as an SDK declaration.
  static FunctionDeclaration declaration(ai.ToolDeclaration t) =>
      FunctionDeclaration(
        t.name,
        t.description,
        parameters: {
          for (final e in t.parameters.entries) e.key: jsonSchema(e.value),
        },
        optionalParameters: t.optional,
      );

  /// A JSON Schema map (type, description, enum, items, properties, required, minimum, maximum) as [JSONSchema].
  static JSONSchema jsonSchema(Map<String, Object?> s) {
    final description = s['description'] as String?;
    final nullable = s['nullable'] as bool?;
    switch (s['type']) {
      case 'string':
        final values = s['enum'];
        if (values is List) {
          return JSONSchema.enumString(
            enumValues: values.cast<String>(),
            description: description,
            nullable: nullable,
          );
        }
        return JSONSchema.string(description: description, nullable: nullable);
      case 'integer':
        return JSONSchema.integer(
          description: description,
          nullable: nullable,
          minimum: (s['minimum'] as num?)?.toInt(),
          maximum: (s['maximum'] as num?)?.toInt(),
        );
      case 'number':
        return JSONSchema.number(
          description: description,
          nullable: nullable,
          minimum: (s['minimum'] as num?)?.toDouble(),
          maximum: (s['maximum'] as num?)?.toDouble(),
        );
      case 'boolean':
        return JSONSchema.boolean(description: description, nullable: nullable);
      case 'array':
        return JSONSchema.array(
          items: jsonSchema((s['items'] as Map).cast<String, Object?>()),
          description: description,
          nullable: nullable,
          minItems: s['minItems'] as int?,
          maxItems: s['maxItems'] as int?,
        );
      case 'object':
        final properties = (s['properties'] as Map? ?? const {})
            .cast<String, Object?>();
        final required = (s['required'] as List? ?? const []).cast<String>();
        return JSONSchema.object(
          properties: {
            for (final e in properties.entries)
              e.key: jsonSchema((e.value as Map).cast<String, Object?>()),
          },
          optionalProperties: [
            for (final k in properties.keys)
              if (!required.contains(k)) k,
          ],
          description: description,
          nullable: nullable,
        );
    }
    throw ArgumentError.value(s['type'], 'type', 'unsupported schema type');
  }

  /// A part with a thought signature. The SDK has no public constructor for one, so the part is sent as raw JSON
  /// in the wire format.
  static Part _signed(Map<String, Object?> json, String signature) =>
      UnknownPart({...json, 'thoughtSignature': signature});

  static List<Content> contents(ai.AiRequest request) => [
    for (final turn in request.turns)
      Content(turn.fromModel ? 'model' : 'user', [
        for (final part in turn.parts)
          switch (part) {
            ai.TextPart(:final text, :final signature) =>
              signature == null
                  ? TextPart(text)
                  : _signed({'text': text}, signature),
            ai.FunctionCallPart(
              :final name,
              :final args,
              :final id,
              :final signature,
            ) =>
              signature == null
                  ? FunctionCall(name, args, id: id)
                  : _signed({
                      'functionCall': {'name': name, 'args': args, 'id': ?id},
                    }, signature),
            ai.FunctionResponsePart(:final name, :final response, :final id) =>
              FunctionResponse(name, response, id: id),
            ai.ImagePart(:final bytes, :final mimeType) => InlineDataPart(
              mimeType,
              bytes,
            ),
            ai.AudioPart(:final bytes, :final mimeType) => InlineDataPart(
              mimeType,
              bytes,
            ),
            ai.VideoPart(:final bytes, :final mimeType) => InlineDataPart(
              mimeType,
              bytes,
            ),
          },
      ]),
  ];

  /// Runs [call] with an HTTP client that aborts its request when the request is cancelled or [timeout] passes, so the
  /// service stops generating. A cancelled request fails with `Cancelled`; the client is closed afterwards.
  Future<T> _abortable<T>(
    ai.AiRequest request,
    Duration timeout,
    Future<T> Function(http.Client client) call,
  ) async {
    final token = request.cancel;
    if (token != null && token.isCancelled)
      throw const ModelCallException(
        Cancelled(detail: 'cancelled before the call'),
      );
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    final detach = token?.onCancel(stop);
    final client = AbortableClient(abort.future);
    try {
      return await call(client).timeout(
        timeout,
        onTimeout: () {
          stop(); // the service stops too, not only the wait
          throw TimeoutException('model call timed out', timeout);
        },
      );
    } catch (e, s) {
      if (token != null && token.isCancelled) {
        throw ModelCallException(
          Cancelled(
            detail: 'cancelled during the call',
            cause: e,
            causeStack: s,
          ),
        );
      }
      throw mapError(e, s, request.role);
    } finally {
      detach?.call();
      client.close();
    }
  }

  @override
  Future<ai.ModelResponse> generate(
    ModelEntry entry,
    ModelRole role,
    ai.AiRequest request,
  ) {
    return _abortable(request, Duration(milliseconds: entry.timeoutMs), (
      client,
    ) async {
      final model = _model(entry, request, client);
      if (request.onThought != null) {
        return _generateReadingThoughts(model, entry, role, request);
      }
      final response = await model.generateContent(contents(request));
      return ai.ModelResponse(
        text: response.text ?? '',
        modelId: entry.modelId,
        servedRole: role,
        usage: usageOf(response.usageMetadata),
        audio: _audio(response),
        parts: answerParts(response),
      );
    });
  }

  /// The same complete response as `generateContent`, read as a stream so the heading of each thought summary is
  /// reported to [ai.AiRequest.onThought] while the model is still reasoning.
  Future<ai.ModelResponse> _generateReadingThoughts(
    GenerativeModel model,
    ModelEntry entry,
    ModelRole role,
    ai.AiRequest request,
  ) async {
    final headings = ThoughtHeadings();
    final parts = <ai.PromptPart>[];
    final text = StringBuffer();
    final audio = BytesBuilder(copy: false);
    UsageMetadata? usage;
    await for (final chunk in model.generateContentStream(contents(request))) {
      if (chunk.usageMetadata != null) usage = chunk.usageMetadata;
      text.write(chunk.text ?? '');
      for (final piece in chunk.candidates.firstOrNull?.content.parts ?? const <Part>[]) {
        if (piece is TextPart && piece.isThought == true) {
          for (final h in headings.add(piece.text)) {
            request.onThought!(h);
          }
        }
      }
      for (final part in answerParts(chunk)) {
        final last = parts.lastOrNull;
        if (part is ai.TextPart && last is ai.TextPart) {
          // The stream cuts text anywhere: the pieces are one text part again, with the newest signature.
          parts[parts.length - 1] = ai.TextPart(last.text + part.text, signature: part.signature ?? last.signature);
        } else {
          parts.add(part);
        }
      }
      final bytes = _audio(chunk);
      if (bytes != null) audio.add(bytes);
    }
    return ai.ModelResponse(
      text: text.toString(),
      modelId: entry.modelId,
      servedRole: role,
      usage: usageOf(usage),
      audio: audio.isEmpty ? null : audio.takeBytes(),
      parts: parts,
    );
  }

  @override
  Stream<ai.ModelChunk> generateStream(
    ModelEntry entry,
    ModelRole role,
    ai.AiRequest request,
  ) async* {
    final token = request.cancel;
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    final detach = token?.onCancel(stop);
    final client = AbortableClient(abort.future);
    final stream = _model(
      entry,
      request,
      client,
    ).generateContentStream(contents(request));
    try {
      // The timeout applies to the gap between chunks, so a long reply that keeps streaming is not cut off.
      await for (final chunk in stream.timeout(
        Duration(milliseconds: entry.timeoutMs),
      )) {
        final usage = chunk.usageMetadata;
        yield ai.ModelChunk(
          text: chunk.text ?? '',
          usage: usage == null ? null : usageOf(usage),
          audio: _audio(chunk),
        );
      }
    } catch (e, s) {
      stop();
      if (token != null && token.isCancelled)
        throw ModelCallException(Cancelled(cause: e, causeStack: s));
      throw mapError(e, s, role);
    } finally {
      detach?.call();
      client.close();
    }
  }

  /// The first candidate's text and function call parts, in order, with their thought signatures. Thought
  /// summaries are dropped.
  static List<ai.PromptPart> answerParts(GenerateContentResponse r) {
    final content = r.candidates.firstOrNull?.content;
    if (content == null) return const [];
    String? signature(Part p) =>
        (p.toJson() as Map<String, Object?>)['thoughtSignature'] as String?;
    return [
      for (final p in content.parts)
        if (p.isThought != true)
          if (p is TextPart)
            ai.TextPart(p.text, signature: signature(p))
          else if (p is FunctionCall)
            ai.FunctionCallPart(
              p.name,
              p.args,
              id: p.id,
              signature: signature(p),
            ),
    ];
  }

  static Uint8List? _audio(GenerateContentResponse r) => r.inlineDataParts
      .where((p) => p.mimeType.startsWith('audio/'))
      .firstOrNull
      ?.bytes;

  /// The SDK does not export its modality type, so counts travel as (name, count) pairs.
  static Modality? _modality(String name) => switch (name) {
    'text' || 'document' => Modality.text,
    'image' => Modality.image,
    'audio' => Modality.audio,
    'video' => Modality.video,
    _ => null,
  };

  static Map<Modality, int> _byModality(
    Iterable<(String, int)>? details, {
    int? total,
  }) {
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

  /// SDK and transport errors to categories. The original error and stack travel on the [AppError] so logs show why
  /// the call failed (beta: messages are not dropped).
  static ModelCallException mapError(
    Object e, [
    StackTrace? s,
    ModelRole? modelRole,
  ]) {
    if (e is ModelCallException) return e;
    ModelCallException wrap(
      AppError Function(String detail) build,
      String why, {
      bool failure = false,
      bool notFound = false,
    }) => ModelCallException(
      build("$why | model_role: $modelRole"),
      countsAsFailure: failure,
      notFound: notFound,
    );
    if (e is TimeoutException) {
      return wrap(
        (d) => Timeout(detail: d, cause: e, causeStack: s),
        'model call timed out',
        failure: true,
      );
    }
    if (e is QuotaExceeded) {
      return wrap(
        (d) => RateLimited(detail: d, cause: e, causeStack: s),
        'quota exceeded',
        failure: true,
      );
    }
    if (e is ServerException) {
      final m = e.message.toLowerCase();
      if (m.contains('not found') ||
          m.contains('404') ||
          m.contains('is not supported')) {
        return wrap(
          (d) => ModelUnavailable(detail: d, cause: e, causeStack: s),
          'model not found or unsupported',
          notFound: true,
        );
      }
      if (m.contains('429') ||
          m.contains('resource exhausted') ||
          m.contains('rate limit') ||
          m.contains('quota')) {
        return wrap(
          (d) => RateLimited(detail: d, cause: e, causeStack: s),
          'service rate limit',
          failure: true,
        );
      }
      if (m.contains('too large') ||
          m.contains('payload') ||
          m.contains('413')) {
        return wrap(
          (d) => PayloadTooLarge(detail: d, cause: e, causeStack: s),
          'payload too large',
        );
      }
      if (m.contains('app check') || m.contains('appcheck')) {
        return wrap(
          (d) => ServerError(detail: d, cause: e, causeStack: s),
          'App Check rejected the call',
        );
      }
      return wrap(
        (d) => ServerError(detail: d, cause: e, causeStack: s),
        'service error',
        failure: true,
      );
    }
    if (e is InvalidApiKey ||
        e is ServiceApiNotEnabled ||
        e is UnsupportedUserLocation) {
      return wrap(
        (d) => ModelUnavailable(detail: d, cause: e, causeStack: s),
        'API key, API enablement or location problem',
      );
    }
    // The http package reports socket failures as ClientException on every platform.
    if (e is http.ClientException) {
      return wrap(
        (d) => NetworkUnavailable(detail: d, cause: e, causeStack: s),
        'http client exception',
      );
    }
    if (e is FirebaseException && e.code == 'unavailable') {
      return wrap(
        (d) => NetworkUnavailable(detail: d, cause: e, causeStack: s),
        'firebase unavailable',
      );
    }
    return wrap(
      (d) => Unknown(detail: d, cause: e, causeStack: s),
      'unmapped error from the model call',
    );
  }
}
