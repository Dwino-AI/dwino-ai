// The typed contract of the Hybrid_Bridge (design "Inference routing and the hybrid bridge", A5, Requirement 31.8).
// Plain Dart: the native and web adapters only expose the SDK hybrid calls; every decision (the mode, the cloud model,
// the prompt, billing) is made in Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart' show ModelUsage;

/// Why the on-device model cannot be used or a call failed. Codes only, never content.
final class HybridFailure {
  final String code;
  final bool retryable;
  const HybridFailure(this.code, {this.retryable = false});

  @override
  bool operator ==(Object other) => other is HybridFailure && other.code == code && other.retryable == retryable;

  @override
  int get hashCode => Object.hash(code, retryable);

  @override
  String toString() => 'HybridFailure($code, retryable: $retryable)';
}

/// Availability of the on-device model.
sealed class HybridStatus {
  const HybridStatus();
}

/// Why there is no on-device model.
const String kHybridNoPromptApi = 'no_prompt_api';
const String kHybridDeviceNotEligible = 'device_not_eligible';
const String kHybridNoSdk = 'no_sdk';
const String kHybridReasonUnknown = 'unknown';

/// The status has not been read yet (initial state of the web and channel bridges). Never counts as ready.
final class HybridUnknown extends HybridStatus {
  const HybridUnknown();
  @override
  bool operator ==(Object other) => other is HybridUnknown;
  @override
  int get hashCode => 6;
}

/// This device or browser has no on-device model. Hybrid calls are answered by the cloud. [reason] is one of
/// `no_prompt_api`, `device_not_eligible`, `no_sdk`, `unknown`.
final class HybridUnsupported extends HybridStatus {
  final String reason;
  const HybridUnsupported([this.reason = kHybridReasonUnknown]);
  @override
  bool operator ==(Object other) => other is HybridUnsupported && other.reason == reason;
  @override
  int get hashCode => Object.hash(1, reason);
}

/// The model can be downloaded or initialised once the user asks (or taps, on the web).
final class HybridDownloadable extends HybridStatus {
  const HybridDownloadable();
  @override
  bool operator ==(Object other) => other is HybridDownloadable;
  @override
  int get hashCode => 2;
}

/// A download or initialisation is running. [progress] is 0 to 1, or null when the platform does not report it.
final class HybridDownloading extends HybridStatus {
  final double? progress;
  const HybridDownloading([this.progress]);
  @override
  bool operator ==(Object other) => other is HybridDownloading && other.progress == progress;
  @override
  int get hashCode => Object.hash(3, progress);
}

final class HybridReady extends HybridStatus {
  const HybridReady();
  @override
  bool operator ==(Object other) => other is HybridReady;
  @override
  int get hashCode => 4;
}

final class HybridFailed extends HybridStatus {
  final HybridFailure failure;
  const HybridFailed(this.failure);
  @override
  bool operator ==(Object other) => other is HybridFailed && other.failure == failure;
  @override
  int get hashCode => Object.hash(5, failure);
}

/// What the on-device model accepts.
final class HybridCapabilities {
  final bool supportsImage;

  /// Input limit of the on-device model in tokens.
  final int maxInputTokens;
  const HybridCapabilities({required this.supportsImage, required this.maxInputTokens});

  /// Used until the bridge reports its own: nothing is supported.
  static const HybridCapabilities none = HybridCapabilities(supportsImage: false, maxInputTokens: 0);

  @override
  bool operator ==(Object other) =>
      other is HybridCapabilities && other.supportsImage == supportsImage && other.maxInputTokens == maxInputTokens;

  @override
  int get hashCode => Object.hash(supportsImage, maxInputTokens);
}

/// The SDK inference modes the app uses.
enum HybridMode {
  /// The SDK tries the on-device model and answers from the cloud when it cannot.
  preferOnDevice('prefer_on_device'),

  /// On-device only: the call fails rather than reach the cloud. Never charged.
  onlyOnDevice('only_on_device'),

  /// Cloud only, through the hybrid SDK.
  onlyInCloud('only_in_cloud');

  final String wire;
  const HybridMode(this.wire);
}

/// Which model answered.
enum InferenceSource { onDevice, inCloud }

/// One image of a request.
final class HybridImage {
  final Uint8List bytes;
  final String mimeType;
  const HybridImage(this.bytes, this.mimeType);
}

/// One self-contained generation: a single prompt, no history, no tools (design A7). The system instruction and any
/// response schema are already written into [prompt] by Dart.
final class HybridRequest {
  final String prompt;
  final HybridImage? image;
  final HybridMode mode;

  /// The cloud model of the role, from the Model_Registry. Required unless [mode] is [HybridMode.onlyOnDevice].
  final String? cloudModel;
  final int? maxOutputTokens;
  final Duration timeout;
  const HybridRequest({
    required this.prompt,
    required this.mode,
    this.image,
    this.cloudModel,
    this.maxOutputTokens,
    this.timeout = const Duration(seconds: 150),
  });
}

/// The answer of a hybrid call.
final class HybridResponse {
  final String text;
  final InferenceSource source;

  /// The usage metadata of a cloud answer. Null for an on-device answer, or when the SDK reported none.
  final ModelUsage? usage;
  const HybridResponse({required this.text, required this.source, this.usage});
}

/// One event of a streamed call: the text so far, and on the last event the source and the usage.
final class HybridChunk {
  final String text;
  final HybridResponse? done;
  const HybridChunk(this.text, {this.done});
}

/// Stops a request in flight. The bridge cancels the native or browser work where the platform allows it.
class HybridCancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final l in List.of(_listeners)) {
      l();
    }
    _listeners.clear();
  }

  /// Runs [listener] on cancel, at once when already cancelled. Returns a function that removes it.
  void Function() onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

/// A generation failed: the model gave an error, timed out or was cancelled.
class HybridException implements Exception {
  final HybridFailure failure;

  /// The native or SDK error this was derived from, for logs.
  final Object? cause;
  final StackTrace? causeStack;
  const HybridException(this.failure, {this.cause, this.causeStack});
  String get code => failure.code;
  @override
  String toString() =>
      'HybridException(${failure.code}${cause == null ? '' : ', cause: ${cause.runtimeType}: $cause'})';
}

/// The Firebase AI Logic hybrid SDK of the platform, behind one interface.
abstract interface class HybridBridge {
  /// False where the platform has no hybrid SDK: calls then use the cloud client (Requirement 31.9).
  bool get available;

  /// The status of the on-device model. [HybridUnknown] until the first [refresh] (web and channel bridges).
  HybridStatus get status;

  /// Emits every status change.
  Stream<HybridStatus> get statuses;

  HybridCapabilities get capabilities;

  /// Reads the platform status again.
  Future<HybridStatus> refresh();

  /// Starts the download or the initialisation of the on-device model, so a feature can offer it before its first
  /// call. On the web this must run inside a user gesture. Progress arrives on [statuses].
  Future<HybridStatus> prepare();

  /// Runs [request]. Throws [HybridException].
  Future<HybridResponse> generate(HybridRequest request, {HybridCancelToken? cancel});

  /// Runs [request] as a stream. Throws [HybridException].
  Stream<HybridChunk> generateStream(HybridRequest request, {HybridCancelToken? cancel});

  Future<void> dispose();
}
