// Parses the plain maps that the native and web adapters send (design: "Every message is a plain map validated by a
// typed parser; unknown shapes become `failed`"). Pure Dart, so the same parser serves every platform.
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';

const String kHybridBadMessage = 'bad_message';
const String kHybridCancelled = 'cancelled';
const String kHybridTimeout = 'timeout';
const String kHybridNotReady = 'not_ready';
const String kHybridUnsupportedInput = 'unsupported_input';

abstract final class HybridCodec {
  /// `{state: unsupported|downloadable|downloading|ready|failed, progress?, code?, retryable?}`. Anything else is a
  /// failure with the code `bad_message`.
  static HybridStatus status(Object? message) {
    if (message is! Map) return const HybridFailed(HybridFailure(kHybridBadMessage));
    switch (message['state']) {
      case 'unsupported':
        return const HybridUnsupported();
      case 'downloadable':
        return const HybridDownloadable();
      case 'downloading':
        final p = message['progress'];
        return HybridDownloading(p is num && p.isFinite ? p.toDouble().clamp(0.0, 1.0) : null);
      case 'ready':
        return const HybridReady();
      case 'failed':
        final code = message['code'];
        return HybridFailed(
          HybridFailure(
            code is String && code.isNotEmpty ? code : kHybridBadMessage,
            retryable: message['retryable'] == true,
          ),
        );
    }
    return const HybridFailed(HybridFailure(kHybridBadMessage));
  }

  /// `{supportsImage, maxInputTokens, structuredOutput}`. Anything else means nothing is supported.
  static HybridCapabilities capabilities(Object? message) {
    if (message is! Map) return HybridCapabilities.none;
    final image = message['supportsImage'];
    final tokens = message['maxInputTokens'];
    final structured = message['structuredOutput'];
    if (image is! bool || tokens is! int || tokens < 0 || structured is! bool) return HybridCapabilities.none;
    return HybridCapabilities(supportsImage: image, maxInputTokens: tokens, structuredOutput: structured);
  }

  /// `{text}` from a one-shot generation. Throws [HybridException] for an error map or an unknown shape.
  static String text(Object? message) {
    if (message is Map) {
      final error = message['error'];
      if (error is String) {
        throw HybridException(HybridFailure(error, retryable: message['retryable'] == true));
      }
      final text = message['text'];
      if (text is String) return text;
    }
    throw const HybridException(HybridFailure(kHybridBadMessage));
  }

  /// One event of a stream: `{text}` (the text so far), `{done: true}` or `{error}`. Returns null for done.
  static String? streamEvent(Object? message) {
    if (message is Map && message['done'] == true) return null;
    return text(message);
  }

  /// The JSON object inside a model answer: the text between the first `{` and the last `}`, which drops code fences
  /// and a sentence before or after it. The whole text when there is no object.
  static String jsonObjectText(String answer) {
    final start = answer.indexOf('{');
    final end = answer.lastIndexOf('}');
    return start >= 0 && end > start ? answer.substring(start, end + 1) : answer.trim();
  }

  static Map<String, Object?> request(HybridRequest r, {required String id}) => {
    'id': id,
    'prompt': r.prompt,
    'timeoutMs': r.timeout.inMilliseconds,
    if (r.jsonSchema != null) 'jsonSchema': r.jsonSchema,
    if (r.image != null) ...{'imageBytes': r.image!.bytes, 'imageMime': r.image!.mimeType},
  };
}
