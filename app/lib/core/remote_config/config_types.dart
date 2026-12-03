import 'package:freezed_annotation/freezed_annotation.dart';

part '../../generated/core/remote_config/config_types.freezed.dart';

// Typed, immutable Remote_Config sections. They are built only by the validators in `section_parsers.dart`
// (hand-written, so the rules can mirror the shared JSON Schema), never by json_serializable.

/// Logical role that selects a Cloud_Model.
enum ModelRole {
  tutorLlm('tutor_llm'),
  transcriptionLlm('transcription_llm'),
  summaryLlm('summary_llm'),
  companionLlm('companion_llm'),
  tutorTts('tutor_tts');

  final String wire;
  const ModelRole(this.wire);

  static ModelRole? fromWire(String wire) {
    for (final r in values) {
      if (r.wire == wire) return r;
    }
    return null;
  }
}

/// Which Firebase AI Logic backend serves the AI calls: the Gemini Developer API, or the Agent Platform Gemini API
/// (formerly Vertex AI). Chosen by Remote_Config (`cfg_models.aiBackend`).
enum AiBackend {
  googleAi('google_ai'),
  agentPlatform('agent_platform');

  /// The value sent to the native and web handlers, and stored in Remote_Config.
  final String wire;
  const AiBackend(this.wire);

  static AiBackend? fromWire(String wire) {
    for (final b in values) {
      if (b.wire == wire) return b;
    }
    return null;
  }
}

enum Modality { text, image, audio, video }

enum PriceUnit {
  perMillionTokens('per_million_tokens'),
  perSecondAudio('per_second_audio'),
  perThousandCharacters('per_thousand_characters');

  final String wire;
  const PriceUnit(this.wire);

  static PriceUnit? fromWire(String wire) {
    for (final u in values) {
      if (u.wire == wire) return u;
    }
    return null;
  }
}

/// Price components of a model request.
enum RateKind { textIn, imageIn, audioIn, videoIn, cachedIn, textOut, audioOut, reasoningOut }

/// Kill switches. A flag missing from Remote_Config takes its default value.
enum Flag {
  tutor,
  summarize,
  translate,
  quiz,
  game,
  cloudTts,
  localTts,
  hybridInference,
  semanticSearch,
  creditTopUp,
  creditRequests,
  serverCredits,
  workspaceJoining,
  analytics,
  maintenance,
  teacherWorkspaces,

  /// Turns on to make every client discard its cached Self_Test results and run them again (Requirement 32.12).
  selfTestRefresh,
}

enum AppPlatform { android, ios, macos, web }

// ---- models ----

@freezed
abstract class ModelEntry with _$ModelEntry {
  const factory ModelEntry({
    required String modelId,
    required bool enabled,
    required int maxOutputTokens,
    required int timeoutMs,
    ModelRole? fallbackRole,
    required Set<Modality> inputModalities,
    required bool streaming,
  }) = _ModelEntry;
}

@freezed
abstract class ModelsConfig with _$ModelsConfig {
  const factory ModelsConfig({
    required Map<ModelRole, ModelEntry> roles,
    @Default(AiBackend.googleAi) AiBackend aiBackend,
  }) = _ModelsConfig;
}

// ---- pricing ----

@freezed
abstract class Rate with _$Rate {
  const factory Rate({required PriceUnit unit, required int microCredits}) = _Rate;
}

@freezed
abstract class ModelPrice with _$ModelPrice {
  const factory ModelPrice({
    required String priceVersion,
    required DateTime effectiveFrom,
    required Map<RateKind, Rate> rates,
  }) = _ModelPrice;
}

/// Ratios used only for estimates and plausibility ranges, never for the final cost.
@freezed
abstract class TokenRatios with _$TokenRatios {
  const factory TokenRatios({
    required double videoTokensPerSecond,
    required double audioTokensPerSecond,
    required double imageTokensPerTile,
    required double charactersPerToken,
  }) = _TokenRatios;
}

@freezed
abstract class PricingConfig with _$PricingConfig {
  const factory PricingConfig({required Map<String, ModelPrice> models, required TokenRatios tokenRatios}) =
      _PricingConfig;
}

// ---- credits and limits ----

@freezed
abstract class CreditsConfig with _$CreditsConfig {
  const factory CreditsConfig({
    required int lowBalanceMicro,
    required int reservationTtlSeconds,
    required int reservationMarginPct,
    required int maxReservationMicro,
    required int overrunCapPct,
    required int unreportedChargePct,
    required int confirmCostThresholdMicro,
    required int teacherShardCount,
    required int lateAdjustmentWindowHours,

    /// Alert when debited credits divided by model usage falls below this ratio.
    required double anomalyRatioMin,
  }) = _CreditsConfig;
}

@freezed
abstract class LimitsConfig with _$LimitsConfig {
  const factory LimitsConfig({
    required int dailyRequestsPerUser,
    required int dailyRequestsPerWorkspace,
    required int reservationsPerMinute,
    required int uploadMaxBytes,
    required int turnVideoMaxBytes,
    required int turnMaxSeconds,
    required int companionResultMaxBytes,
  }) = _LimitsConfig;
}

// ---- thresholds ----

@freezed
abstract class VadThresholds with _$VadThresholds {
  const factory VadThresholds({required double threshold, required int minSpeechMs, required int minSilenceMs}) =
      _VadThresholds;
}

@freezed
abstract class TurnDetectorThresholds with _$TurnDetectorThresholds {
  const factory TurnDetectorThresholds({
    required double threshold,
    required int unfinishedTimeoutMs,

    /// Silence timeout that ends a turn when the Turn_Detector is unavailable.
    required int fallbackSilenceMs,
  }) = _TurnDetectorThresholds;
}

@freezed
abstract class SelfTestThresholds with _$SelfTestThresholds {
  const factory SelfTestThresholds({
    required double silenceRmsFloor,
    required double speechSilenceSeparation,
    required double durationRatioMin,
    required double durationRatioMax,
  }) = _SelfTestThresholds;
}

/// Score deltas of the True_False_Game.
@freezed
abstract class GameScores with _$GameScores {
  const factory GameScores({
    required int flagFalse,
    required int flagFalseWithReason,
    required int confirmTrue,
    required int wrongJudgement,
    required int wrongAnswerToTutor,
    required int correctAnswerToTutor,
  }) = _GameScores;
}

@freezed
abstract class ThresholdsConfig with _$ThresholdsConfig {
  const factory ThresholdsConfig({
    /// Size of the video window and the point after which older turns are transcribed.
    required int transcriptionThreshold,
    required VadThresholds vad,
    required TurnDetectorThresholds turnDetector,
    required SelfTestThresholds selfTest,
    required GameScores game,
  }) = _ThresholdsConfig;
}

// ---- flags, app, consent, browsers ----

@freezed
abstract class FlagsConfig with _$FlagsConfig {
  const FlagsConfig._();

  const factory FlagsConfig({required Map<Flag, bool> values}) = _FlagsConfig;

  bool isOn(Flag flag) => values[flag] ?? false;
}

@freezed
abstract class VersionRequirement with _$VersionRequirement {
  const factory VersionRequirement({required String minVersion, required String recommendedVersion}) =
      _VersionRequirement;
}

/// One downloadable file of the Model_Pack.
@freezed
abstract class ModelPackFile with _$ModelPackFile {
  const factory ModelPackFile({
    required String id,
    required String url,
    required String sha256,
    required int sizeBytes,
    required bool required,
  }) = _ModelPackFile;
}

@freezed
abstract class AppSection with _$AppSection {
  const factory AppSection({
    required Map<AppPlatform, VersionRequirement> versions,
    required int minSchemaVersion,
    required String maintenanceMessageKey,
    required List<ModelPackFile> modelPack,
  }) = _AppSection;
}

@freezed
abstract class ConsentConfig with _$ConsentConfig {
  const factory ConsentConfig({
    required int minimumAge,
    required int consentAge,
    required String termsVersion,
    required String privacyVersion,
  }) = _ConsentConfig;
}

/// Minimum browser versions of the Support_Matrix (`chrome`, `edge`, `firefox`, `safari`).
@freezed
abstract class BrowserSupportConfig with _$BrowserSupportConfig {
  const factory BrowserSupportConfig({required Map<String, String> minVersions}) = _BrowserSupportConfig;
}
