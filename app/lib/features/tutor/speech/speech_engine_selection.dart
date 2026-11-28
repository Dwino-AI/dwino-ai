// Which engine speaks the Tutor's reply (Requirement 29.3, 29.4, 13.8, 32.10, Property 36). Pure Dart.

import 'package:dwino_ai/core/ai/model_variant.dart';

enum SpeechEngine {
  /// Phonon on the device. Free.
  local,

  /// The `tutor_tts` cloud model. Costs credits.
  cloud,

  /// Nothing is synthesised: the reply shows as captions only.
  captionsOnly,
}

/// What decides the engine.
class SpeechEngineInputs {
  /// The Local_TTS model is installed, passed its Self_Test and the platform supports it.
  final bool localAvailable;

  /// Its voices cover the language of the reply.
  final bool localCoversLocale;

  /// The user's setting and the `localTts` flag both allow it.
  final bool localEnabled;

  /// The `cloudTts` flag is on and the `tutor_tts` model is usable.
  final bool cloudAvailable;

  /// The balance can cover the speech of a reply.
  final bool cloudAffordable;
  const SpeechEngineInputs({
    required this.localAvailable,
    required this.localCoversLocale,
    required this.localEnabled,
    required this.cloudAvailable,
    required this.cloudAffordable,
  });
}

/// Local_TTS when it is available, covers the language and is enabled; otherwise the cloud model. When the cloud
/// cannot be used or paid for, an installed Local_TTS that covers the language still speaks, even if the user had
/// switched it off (Requirement 13.8); otherwise the reply is shown as captions.
SpeechEngine selectSpeechEngine(SpeechEngineInputs i) {
  final localUsable = i.localAvailable && i.localCoversLocale;
  if (localUsable && i.localEnabled) return SpeechEngine.local;
  if (i.cloudAvailable && i.cloudAffordable) return SpeechEngine.cloud;
  if (localUsable) return SpeechEngine.local;
  return SpeechEngine.captionsOnly;
}

/// The variant the voice label shows for [engine]. Null when nothing is spoken (captions only).
ModelVariant? voiceVariantOf(SpeechEngine engine) => switch (engine) {
  SpeechEngine.local => ModelVariant.onDevice,
  SpeechEngine.cloud => ModelVariant.cloud,
  SpeechEngine.captionsOnly => null,
};
