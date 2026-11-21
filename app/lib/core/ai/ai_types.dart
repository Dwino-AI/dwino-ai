import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// One part of a prompt. The estimator needs the size of each part; the model call needs the bytes.
sealed class PromptPart {
  const PromptPart();
}

final class TextPart extends PromptPart {
  final String text;
  const TextPart(this.text);
}

/// An image. [tiles] is how many 768×768 tiles the model bills for it (1 for small images).
final class ImagePart extends PromptPart {
  final Uint8List bytes;
  final String mimeType;
  final int tiles;
  const ImagePart(this.bytes, {required this.mimeType, this.tiles = 1});
}

final class AudioPart extends PromptPart {
  final Uint8List bytes;
  final String mimeType;
  final Duration duration;
  const AudioPart(this.bytes, {required this.mimeType, required this.duration});
}

final class VideoPart extends PromptPart {
  final Uint8List bytes;
  final String mimeType;
  final Duration duration;
  const VideoPart(this.bytes, {required this.mimeType, required this.duration});
}

/// One role turn of the prompt (the model sees a conversation).
class PromptTurn {
  final bool fromModel;
  final List<PromptPart> parts;
  const PromptTurn.user(this.parts) : fromModel = false;
  const PromptTurn.model(this.parts) : fromModel = true;
}

/// A cloud AI request as features build it. It holds content only in memory; nothing here is logged.
class AiRequest {
  final ModelRole role;
  final List<PromptTurn> turns;
  final String? systemInstruction;
  final String workspaceId;
  final String actorId;
  final String? sessionId;
  final LedgerReason reason;

  /// The kill switch of the feature, if any (for example `tutor` or a Companion_Tool flag).
  final Flag? flag;

  /// Set to retry the same logical request: it keeps the Request_Id so a settled call is never charged twice.
  final String? requestId;

  /// JSON response schema for structured output, as a map in the Firebase AI Logic schema format.
  final Map<String, Object?>? responseSchema;

  /// Extra output the estimate must cover beyond the text output limit (for example audio seconds of a TTS reply,
  /// in the units of the rate).
  final Map<RateKind, int> extraOutputEstimate;
  const AiRequest({
    required this.role,
    required this.turns,
    this.systemInstruction,
    required this.workspaceId,
    required this.actorId,
    this.sessionId,
    required this.reason,
    this.flag,
    this.requestId,
    this.responseSchema,
    this.extraOutputEstimate = const {},
  });

  Iterable<PromptPart> get parts sync* {
    if (systemInstruction != null) yield TextPart(systemInstruction!);
    for (final t in turns) {
      yield* t.parts;
    }
  }
}

/// Token counts as the model reports them. Independent of the SDK, so the cost logic is testable.
class ModelUsage {
  /// Prompt tokens by modality (including cached tokens).
  final Map<Modality, int> prompt;

  /// The part of the prompt served from the cache, by modality.
  final Map<Modality, int> cached;

  /// Output tokens by modality.
  final Map<Modality, int> candidates;
  final int thoughts;
  const ModelUsage({this.prompt = const {}, this.cached = const {}, this.candidates = const {}, this.thoughts = 0});

  bool get isEmpty => prompt.values.every((v) => v == 0) && candidates.values.every((v) => v == 0) && thoughts == 0;
}

/// A complete model response.
class ModelResponse {
  final String text;

  /// The model that served the request (after any fallback); it is the one billed.
  final String modelId;
  final ModelRole servedRole;
  final ModelUsage usage;

  /// Inline audio of a speech response.
  final Uint8List? audio;
  const ModelResponse({
    required this.text,
    required this.modelId,
    required this.servedRole,
    required this.usage,
    this.audio,
  });
}

/// One streamed chunk. The last chunk of a complete stream carries the usage.
class ModelChunk {
  final String text;
  final ModelUsage? usage;
  final Uint8List? audio;
  const ModelChunk({this.text = '', this.usage, this.audio});
}
