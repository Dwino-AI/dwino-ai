import 'dart:async';

import 'package:dwino_ai/features/tutor/voice/audio_capture.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/features/tutor/voice/microphone_providers.g.dart';

@Riverpod(keepAlive: true)
AudioCapture audioCapture(Ref ref) => RecordAudioCapture();

/// One microphone for the session screen. The screen calls `open` and `close`; the app lifecycle releases the
/// recorder in the background by itself.
@Riverpod(keepAlive: true)
MicrophoneController microphone(Ref ref) {
  final controller = MicrophoneController(ref.watch(audioCaptureProvider));
  final lifecycle = AppLifecycleListener(
    onStateChange: (s) => unawaited(controller.setForeground(s == AppLifecycleState.resumed)),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    unawaited(controller.dispose());
  });
  return controller;
}
