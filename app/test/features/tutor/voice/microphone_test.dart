import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/audio_capture.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/pre_roll_buffer.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCapture implements AudioCapture {
  MicPermission permission = MicPermission.granted;
  bool failStart = false;
  int starts = 0, stops = 0;
  StreamController<Uint8List>? controller;

  bool get recording => controller != null && stops < starts;

  @override
  Future<MicPermission> ensurePermission() async => permission;

  @override
  Future<Stream<Uint8List>> start() async {
    if (failStart) throw StateError('no recorder');
    starts++;
    return (controller = StreamController<Uint8List>()).stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    await controller?.close();
  }
}

void main() {
  group('PreRollBuffer', () {
    test('keeps the newest 500 ms, oldest first', () {
      final b = PreRollBuffer(sampleRate: 10, length: const Duration(milliseconds: 500)); // capacity 5
      b.addSamples(Int16List.fromList([1, 2, 3]));
      expect(b.snapshot(), [1, 2, 3]);
      b.addSamples(Int16List.fromList([4, 5, 6, 7]));
      expect(b.snapshot(), [3, 4, 5, 6, 7]);
      expect(b.length, 5);
    });

    test('decodes little-endian PCM16 bytes and clears', () {
      final b = PreRollBuffer(sampleRate: 10, length: const Duration(milliseconds: 500));
      b.addBytes(Uint8List.fromList([0x01, 0x00, 0xff, 0xff]));
      expect(b.snapshot(), [1, -1]);
      b.clear();
      expect(b.snapshot(), isEmpty);
    });

    test('capacity is 8000 samples at 16 kHz', () => expect(PreRollBuffer().capacity, 8000));
  });

  group('MicrophoneController', () {
    test('records only while open, unmuted and in the foreground', () async {
      final capture = FakeCapture();
      final mic = MicrophoneController(capture);
      expect(mic.state, MicState.closed);
      await mic.open();
      expect(mic.state, MicState.listening);
      expect(capture.recording, isTrue);

      await mic.setMuted(true);
      expect(mic.state, MicState.idle);
      expect(capture.recording, isFalse);

      await mic.setMuted(false);
      expect(capture.recording, isTrue);

      await mic.setForeground(false);
      expect(capture.recording, isFalse);
      await mic.setForeground(true);
      expect(capture.recording, isTrue);

      await mic.close();
      expect(mic.state, MicState.closed);
      expect(capture.recording, isFalse);
    });

    test('forwards audio chunks', () async {
      final capture = FakeCapture();
      final mic = MicrophoneController(capture);
      final got = <Uint8List>[];
      mic.audio.listen(got.add);
      await mic.open();
      capture.controller!.add(Uint8List.fromList([1, 2]));
      await Future<void>.delayed(Duration.zero);
      expect(got.single, [1, 2]);
    });

    test('a refused permission means draw-only mode and no recorder', () async {
      final capture = FakeCapture()..permission = MicPermission.denied;
      final mic = MicrophoneController(capture);
      await mic.open();
      expect(mic.state, MicState.permissionDenied);
      expect(capture.starts, 0);
      capture.permission = MicPermission.granted;
      await mic.retryPermission();
      expect(mic.state, MicState.listening);
    });

    test('a recorder that fails to start is reported and released', () async {
      final capture = FakeCapture()..failStart = true;
      final mic = MicrophoneController(capture);
      await mic.open();
      expect(mic.state, MicState.failed);
      capture.failStart = false;
      await mic.retryPermission();
      expect(mic.state, MicState.listening);
    });

    test('quick mute and unmute never leave two recorders', () async {
      final capture = FakeCapture();
      final mic = MicrophoneController(capture);
      await mic.open();
      unawaited(mic.setMuted(true));
      unawaited(mic.setMuted(false));
      await mic.setMuted(true);
      expect(capture.recording, isFalse);
      expect(capture.starts - capture.stops, 0);
    });

    test('opening muted does not start the recorder', () async {
      final capture = FakeCapture();
      final mic = MicrophoneController(capture);
      await mic.open(muted: true);
      expect(capture.starts, 0);
      expect(mic.state, MicState.idle);
    });
  });
}
