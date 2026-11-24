// Parses the plain maps the native and web adapters send (design: "Every message is a plain map validated by a typed
// parser; unknown shapes become `failed`"). The adapters pass the SDK values through as they are; this file turns them
// into the typed contract. Pure Dart.
import 'package:dwino_ai/core/ai/ai_types.dart' show ModelUsage;
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart' show Modality;

const String kHybridBadMessage = 'bad_message';
const String kHybridCancelled = 'cancelled';
const String kHybridTimeout = 'timeout';
const String kHybridNotReady = 'not_ready';
const String kHybridUnsupportedInput = 'unsupported_input';

/// Apple Intelligence is off: the OS downloads the model once the user turns it on in Settings.
const String kHybridAppleIntelligenceOff = 'apple_intelligence_not_enabled';

/// The `modelVersion` that the Apple SDK reports for an answer of the system model.
const String kAppleSystemModelName = 'apple-foundation-models-system-language-model';

abstract final class HybridCodec {
  /// The SDK status of the on-device model: `{status: AVAILABLE|DOWNLOADABLE|DOWNLOADING|UNAVAILABLE}` from Android,
  /// `{status: available|downloadable|downloading|unavailable}` from Chrome, and the Apple availability
  /// (`available`, `deviceNotEligible`, `appleIntelligenceNotEnabled`, `modelNotReady`, `unknown`). Anything else is a
  /// `bad_message` failure.
  static HybridStatus status(Object? message) {
    if (message is! Map) return const HybridFailed(HybridFailure(kHybridBadMessage));
    final value = message['status'];
    if (value is! String) return const HybridFailed(HybridFailure(kHybridBadMessage));
    return switch (value.toLowerCase()) {
      'available' => const HybridReady(),
      'downloadable' => const HybridDownloadable(),
      'downloading' => const HybridDownloading(),
      'unavailable' || 'devicenoteligible' => const HybridUnsupported(kHybridDeviceNotEligible),
      'unknown' => const HybridUnsupported(),
      // The OS is still downloading the model; it cannot be started or followed from the app.
      'modelnotready' => const HybridDownloading(),
      'appleintelligencenotenabled' => const HybridFailed(HybridFailure(kHybridAppleIntelligenceOff, retryable: true)),
      _ => const HybridFailed(HybridFailure(kHybridBadMessage)),
    };
  }

  /// One download event: `{event: started, bytesToDownload}`, `{event: progress, bytesDownloaded}`,
  /// `{event: completed}`, `{event: failed}` (Android), or `{event: progress, fraction}` (web). [total] is the size of
  /// the download from the `started` event. Returns the status the event means, or null for an unknown event.
  static HybridStatus? downloadEvent(Object? message, {int? total}) {
    if (message is! Map) return null;
    switch (message['event']) {
      case 'started':
        return const HybridDownloading(0);
      case 'progress':
        final fraction = message['fraction'];
        if (fraction is num && fraction.isFinite) return HybridDownloading(fraction.toDouble().clamp(0.0, 1.0));
        final done = message['bytesDownloaded'];
        if (done is int && total != null && total > 0) return HybridDownloading((done / total).clamp(0.0, 1.0));
        return const HybridDownloading();
      case 'completed':
        return const HybridReady();
      case 'failed':
        return const HybridFailed(HybridFailure('download_failed', retryable: true));
    }
    return null;
  }

  /// A complete answer: `{text, inferenceSource, usage?}` (Android, web) or `{text, modelVersion, usage?}` (Apple, where
  /// the model name tells which model answered). Throws [HybridException] for `{error}` or an unknown shape.
  static HybridResponse response(Object? message) {
    if (message is Map) {
      final error = message['error'];
      if (error is String) throw HybridException(HybridFailure(error, retryable: message['retryable'] == true));
      final text = message['text'];
      final source = _sourceOf(message);
      if (text is String && source != null) {
        return HybridResponse(
          text: text,
          source: source,
          usage: source == InferenceSource.inCloud ? usage(message['usage']) : null,
        );
      }
    }
    throw const HybridException(HybridFailure(kHybridBadMessage));
  }

  /// One stream event: `{text}` (a new piece, Android and web), `{snapshot}` (the whole text so far, Apple),
  /// `{done: true, inferenceSource | modelVersion, usage?}` or `{error}`.
  static HybridChunk chunk(Object? message, String soFar) {
    if (message is Map) {
      final error = message['error'];
      if (error is String) throw HybridException(HybridFailure(error, retryable: message['retryable'] == true));
      if (message['done'] == true) {
        final source = _sourceOf(message);
        if (source == null) throw const HybridException(HybridFailure(kHybridBadMessage));
        return HybridChunk(
          soFar,
          done: HybridResponse(
            text: soFar,
            source: source,
            usage: source == InferenceSource.inCloud ? usage(message['usage']) : null,
          ),
        );
      }
      final text = message['text'];
      if (text is String) return HybridChunk(soFar + text);
      final snapshot = message['snapshot'];
      if (snapshot is String) return HybridChunk(snapshot);
    }
    throw const HybridException(HybridFailure(kHybridBadMessage));
  }

  static InferenceSource? _sourceOf(Map<Object?, Object?> m) {
    final source = _source(m['inferenceSource']);
    if (source != null) return source;
    final model = m['modelVersion'];
    if (model is! String || model.isEmpty) return null;
    return model == kAppleSystemModelName ? InferenceSource.onDevice : InferenceSource.inCloud;
  }

  /// `ON_DEVICE` / `IN_CLOUD` (Android), `on_device` / `in_cloud` (web).
  static InferenceSource? _source(Object? value) => switch (value is String ? value.toLowerCase() : null) {
    'on_device' => InferenceSource.onDevice,
    'in_cloud' => InferenceSource.inCloud,
    _ => null,
  };

  /// The SDK usage metadata, passed through as a map: `promptTokenCount`, `candidatesTokenCount`,
  /// `cachedContentTokenCount`, `thoughtsTokenCount`, `toolUsePromptTokenCount` and the `*TokensDetails` lists of
  /// `{modality, tokenCount}`. Null when there is none. Tool-use prompt tokens are billed as input text, as in the
  /// cloud client.
  static ModelUsage? usage(Object? m) {
    if (m is! Map) return null;
    int count(String key) => switch (m[key]) {
      final num n when n.isFinite && n >= 0 => n.toInt(),
      _ => 0,
    };
    final prompt = _byModality(m['promptTokensDetails'], total: count('promptTokenCount'));
    final tool = count('toolUsePromptTokenCount');
    if (tool > 0) prompt[Modality.text] = (prompt[Modality.text] ?? 0) + tool;
    final result = ModelUsage(
      prompt: prompt,
      cached: _byModality(m['cacheTokensDetails'], total: count('cachedContentTokenCount')),
      candidates: _byModality(m['candidatesTokensDetails'], total: count('candidatesTokenCount')),
      thoughts: count('thoughtsTokenCount'),
    );
    return result.isEmpty ? null : result;
  }

  static Map<Modality, int> _byModality(Object? details, {required int total}) {
    final out = <Modality, int>{};
    if (details is List) {
      for (final d in details) {
        if (d is! Map) continue;
        final n = d['tokenCount'];
        if (n is! num || !n.isFinite || n < 0) continue;
        final name = d['modality'];
        final m = switch (name is String ? name.toLowerCase() : '') {
          'image' => Modality.image,
          'audio' => Modality.audio,
          'video' => Modality.video,
          _ => Modality.text,
        };
        out[m] = (out[m] ?? 0) + n.toInt();
      }
    }
    // Without a breakdown the total is billed as text.
    if (out.isEmpty && total > 0) out[Modality.text] = total;
    return out;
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
    'mode': r.mode.wire,
    'timeoutMs': r.timeout.inMilliseconds,
    if (r.cloudModel != null) 'cloudModel': r.cloudModel,
    if (r.maxOutputTokens != null && r.maxOutputTokens! > 0) 'maxOutputTokens': r.maxOutputTokens,
    if (r.image != null) ...{'imageBytes': r.image!.bytes, 'imageMime': r.image!.mimeType},
  };
}
