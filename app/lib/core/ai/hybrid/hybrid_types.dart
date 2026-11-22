// The typed contract of the Hybrid_Bridge (design "Inference routing and the hybrid bridge", Requirement 31.8).
// Plain Dart: the native and web adapters speak these types, and the router decides every fallback (design A5).

import 'package:flutter/foundation.dart';

/// Why the on-device model cannot be used or failed. Codes only, never content.
@immutable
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

/// This device or browser has no on-device model: the cloud route is used silently (Requirement 31.9).
final class HybridUnsupported extends HybridStatus {
  const HybridUnsupported();
  @override
  bool operator ==(Object other) => other is HybridUnsupported;
  @override
  int get hashCode => 1;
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
@immutable
final class HybridCapabilities {
  final bool supportsImage;

  /// Input limit in tokens; the router falls back to the cloud above it.
  final int maxInputTokens;
  final bool structuredOutput;
  const HybridCapabilities({required this.supportsImage, required this.maxInputTokens, required this.structuredOutput});

  /// Used until the bridge reports its own: nothing is supported.
  static const HybridCapabilities none = HybridCapabilities(
    supportsImage: false,
    maxInputTokens: 0,
    structuredOutput: false,
  );

  @override
  bool operator ==(Object other) =>
      other is HybridCapabilities &&
      other.supportsImage == supportsImage &&
      other.maxInputTokens == maxInputTokens &&
      other.structuredOutput == structuredOutput;

  @override
  int get hashCode => Object.hash(supportsImage, maxInputTokens, structuredOutput);
}

/// One image of a request. Android and web take one; Apple devices take none.
@immutable
final class HybridImage {
  final Uint8List bytes;
  final String mimeType;
  const HybridImage(this.bytes, this.mimeType);
}

/// One self-contained generation: single turn, no history, no tools (design A7).
@immutable
final class HybridRequest {
  final String prompt;
  final HybridImage? image;

  /// JSON schema of the answer, as a JSON string. Null for free text.
  final String? jsonSchema;
  final Duration timeout;
  const HybridRequest({required this.prompt, this.image, this.jsonSchema, this.timeout = const Duration(seconds: 30)});
}

/// Stops a request in flight. The bridge cancels the native or browser work where the platform allows it.
class HybridCancelToken {
  bool _cancelled = false;
  final List<VoidCallback> _listeners = [];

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
  VoidCallback onCancel(VoidCallback listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

/// A generation failed: the model gave an error, timed out, was cancelled, or the status is not ready.
class HybridException implements Exception {
  final HybridFailure failure;
  const HybridException(this.failure);

  String get code => failure.code;

  @override
  String toString() => 'HybridException(${failure.code})';
}

/// The on-device model, behind one interface for Android, iOS, macOS and web. It always asks the platform SDK for
/// on-device-only inference: the Dart router decides every fallback, so every cloud call is billed (design A5).
abstract interface class HybridBridge {
  /// The status now. [HybridUnsupported] until the first probe finishes.
  HybridStatus get status;

  /// Emits every status change.
  Stream<HybridStatus> get statuses;

  HybridCapabilities get capabilities;

  /// Reads the platform status again, for example after the user enabled Apple Intelligence.
  Future<HybridStatus> refresh();

  /// Starts the download or the initialisation. On the web this must run inside a user gesture. Completes when the
  /// model is ready or the attempt failed; progress arrives on [statuses].
  Future<HybridStatus> prepare();

  /// Runs [request] and returns the whole answer. Throws [HybridException].
  Future<String> generate(HybridRequest request, {HybridCancelToken? cancel});

  /// Runs [request] and emits the answer as it grows (each event is a new piece of text). Throws [HybridException].
  Stream<String> generateStream(HybridRequest request, {HybridCancelToken? cancel});

  Future<void> dispose();
}
