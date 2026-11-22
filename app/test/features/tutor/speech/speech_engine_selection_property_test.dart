import 'package:dwino_ai/features/tutor/speech/speech_engine_selection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // Feature: dwino-ai-platform, Property 36: Cloud speech selection
  property('Feature: dwino-ai-platform, Property 36: Local_TTS exactly when available, covering and enabled; otherwise the cloud model when it can be used', () {
    forAll(list(boolean(), minLength: 5, maxLength: 5), (b) {
      final i = SpeechEngineInputs(
        localAvailable: b[0],
        localCoversLocale: b[1],
        localEnabled: b[2],
        cloudAvailable: b[3],
        cloudAffordable: b[4],
      );
      final engine = selectSpeechEngine(i);
      final localUsable = b[0] && b[1];
      if (localUsable && b[2]) {
        expect(engine, SpeechEngine.local);
      } else if (b[3] && b[4]) {
        expect(engine, SpeechEngine.cloud);
      } else if (localUsable) {
        // Requirement 13.8: the cloud cannot be used or paid for, so an installed voice still speaks.
        expect(engine, SpeechEngine.local);
      } else {
        expect(engine, SpeechEngine.captionsOnly);
      }
      // The cloud is never chosen when it is unavailable or cannot be paid for.
      if (engine == SpeechEngine.cloud) expect(b[3] && b[4], isTrue);
      // Local is never chosen when it is not available or does not cover the language.
      if (engine == SpeechEngine.local) expect(localUsable, isTrue);
    });
  });
}
