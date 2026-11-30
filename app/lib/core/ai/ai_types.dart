import 'dart:convert';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart' show HybridCancelToken;
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';

/// One part of a prompt. The estimator needs the size of each part; the model call needs the bytes.
sealed class PromptPart {
  const PromptPart();
}

final class TextPart extends PromptPart {
  final String text;

  /// Opaque thought signature the model attached to this part. It must be sent back unchanged with the history.
  final String? signature;
  const TextPart(this.text, {this.signature});
}

/// A tool call the model made (in a response) or made earlier (in the history).
final class FunctionCallPart extends PromptPart {
  final String name;
  final Map<String, Object?> args;
  final String? id;

  /// Opaque thought signature of the call. Models with thinking reject a function call history without it.
  final String? signature;
  const FunctionCallPart(this.name, this.args, {this.id, this.signature});
}

/// The app's answer to a [FunctionCallPart], sent in a user turn.
final class FunctionResponsePart extends PromptPart {
  final String name;
  final Map<String, Object?> response;
  final String? id;
  const FunctionResponsePart(this.name, this.response, {this.id});
}

/// A function the model may call. [parameters] maps each parameter to a JSON Schema object; [optional] lists the
/// parameters that may be left out. Pure data: only the cloud endpoint turns it into SDK types.
class ToolDeclaration {
  final String name;
  final String description;
  final Map<String, Map<String, Object?>> parameters;
  final List<String> optional;
  const ToolDeclaration({
    required this.name,
    required this.description,
    required this.parameters,
    this.optional = const [],
  });

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'parameters': {
      'type': 'object',
      'properties': parameters,
      'required': [
        for (final k in parameters.keys)
          if (!optional.contains(k)) k,
      ],
    },
  };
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

/// Asks the model to answer with speech (the `tutor_tts` role). The audio comes back as 16-bit PCM mono at
/// [kCloudSpeechSampleRate].
class AudioOutput {
  /// A prebuilt voice of the TTS model.
  final String voiceName;

  /// BCP-47 language tag of the speech, or null to let the model decide from the text.
  final String? languageCode;
  const AudioOutput({required this.voiceName, this.languageCode});
}

/// The sample rate of the PCM audio that the Gemini speech models return.
const int kCloudSpeechSampleRate = 24000;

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

  /// Functions the model may call. Empty for tool-less requests.
  final List<ToolDeclaration> tools;

  /// Set for a speech request: the model answers with audio.
  final AudioOutput? audioOutput;

  /// Cancelling it stops the call in flight. A cancelled call is not charged and fails with `Cancelled`.
  final HybridCancelToken? cancel;

  /// Called with the heading of each thought summary while the model reasons. A request with a listener is read as a
  /// stream so the headings arrive early; the result is the same complete response.
  final void Function(String heading)? onThought;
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
    this.tools = const [],
    this.audioOutput,
    this.cancel,
    this.onThought,
  });

  /// Every input part, for estimates. Tool declarations and function parts count as their JSON text.
  Iterable<PromptPart> get parts sync* {
    if (systemInstruction != null) yield TextPart(systemInstruction!);
    if (tools.isNotEmpty) yield TextPart(jsonEncode([for (final t in tools) t.toJson()]));
    for (final t in turns) {
      for (final p in t.parts) {
        yield switch (p) {
          FunctionCallPart(:final name, :final args) => TextPart(jsonEncode({'name': name, 'args': args})),
          FunctionResponsePart(:final name, :final response) => TextPart(
            jsonEncode({'name': name, 'response': response}),
          ),
          _ => p,
        };
      }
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

  /// The answer in order: [TextPart]s and [FunctionCallPart]s, with their thought signatures. Thought summaries
  /// are not included.
  final List<PromptPart> parts;

  /// True when the on-device model of a hybrid call answered: nothing is charged and [modelId] is the cloud model
  /// that would have answered otherwise.
  final bool onDevice;
  const ModelResponse({
    required this.text,
    required this.modelId,
    required this.servedRole,
    required this.usage,
    this.audio,
    this.parts = const [],
    this.onDevice = false,
  });
}

/// One streamed chunk. The last chunk of a complete stream carries the usage.
class ModelChunk {
  final String text;
  final ModelUsage? usage;
  final Uint8List? audio;
  const ModelChunk({this.text = '', this.usage, this.audio});
}
