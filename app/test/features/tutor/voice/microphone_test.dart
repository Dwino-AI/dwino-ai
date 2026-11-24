import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/voice/audio_capture.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/microphone_error.dart';
import 'package:dwino_ai/features/tutor/voice/pre_roll_buffer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

class FakeCapture implements AudioCapture {
  MicPermission permission = MicPermission.granted;
  bool failStart = false;
  Object startError = StateError('no recorder');
  int starts = 0, stops = 0;
  StreamController<Uint8List>? controller;

  bool get recording => controller != null && stops < starts;

  @override
  Future<MicPermission> ensurePermission() async => permission;

  @override
  Future<Stream<Uint8List>> start() async {
    if (failStart) throw startError;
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

  group('mapMicrophoneError', () {
    PlatformException web(String text) => PlatformException(code: 'record', message: text);

    test('recognizes permission, device and security errors', () {
      expect(mapMicrophoneError(web('NotAllowedError: Permission denied')), MicrophoneError.permissionDenied);
      expect(mapMicrophoneError(web('NotFoundError: Requested device not found')), MicrophoneError.noInputDevice);
      expect(mapMicrophoneError(PlatformException(code: 'no_input_device')), MicrophoneError.noInputDevice);
      expect(mapMicrophoneError(web('SecurityError: Permission dismissed')), MicrophoneError.insecureContext);
    });

    test('everything else is other and nothing throws', () {
      expect(mapMicrophoneError(web('NotReadableError: Could not start audio source')), MicrophoneError.other);
      expect(
        mapMicrophoneError(web("TypeError: Cannot read properties of undefined (reading 'getUserMedia')")),
        MicrophoneError.other,
      );
      expect(mapMicrophoneError('whatever'), MicrophoneError.other);
      expect(mapMicrophoneError(_BadToString()), MicrophoneError.other);
    });

    test('is total over arbitrary strings', () {
      for (final text in ['', '\u0000', 'x' * 10000, 'NOTALLOWEDERROR', 'securityerror']) {
        expect(MicrophoneError.values, contains(mapMicrophoneError(text)));
      }
    });

    // Feature: startup-loading-and-browser-capability-rework, Property 5: Microphone errors map to a specific
    // or the generic message. **Validates: Requirements 2.15**
    const known = {
      'NotAllowedError': MicrophoneError.permissionDenied,
      'PermissionDeniedError': MicrophoneError.permissionDenied,
      'NotFoundError': MicrophoneError.noInputDevice,
      'DevicesNotFoundError': MicrophoneError.noInputDevice,
      'SecurityError': MicrophoneError.insecureContext,
    };
    const unknownNames = ['NotReadableError', 'AbortError', 'OverconstrainedError', 'TypeError', 'InvalidStateError'];
    final detail = string(maxLength: 40).filter((s) {
      final t = s.toLowerCase();
      return !['allowed', 'denied', 'found', 'security', 'device', 'permission'].any(t.contains);
    });
    final casing = constantFrom<String Function(String)>([(s) => s, (s) => s.toUpperCase(), (s) => s.toLowerCase()]);

    property('a known DOMException name maps to its result, whatever the case and the message', () {
      forAll(combine3(constantFrom(known.keys.toList()), detail, casing), (v) {
        final (name, message, recase) = v;
        expect(mapMicrophoneError(web(recase('$name: $message'))), known[name]);
      });
    });

    property('an unknown name or arbitrary text maps to other and nothing throws', () {
      forAll(combine3(constantFrom(unknownNames), detail, boolean()), (v) {
        final (name, message, asPlatformError) = v;
        final text = '$name: $message';
        expect(mapMicrophoneError(asPlatformError ? web(text) : text), MicrophoneError.other);
        expect(mapMicrophoneError(message), MicrophoneError.other);
      });
    });

    property('insecureContext only for an error that names a security failure', () {
      forAll(combine2(constantFrom(MicrophoneError.values), detail), (v) {
        final (_, message) = v;
        final text = 'Error: $message';
        expect(
          mapMicrophoneError(web(text)) == MicrophoneError.insecureContext,
          text.toLowerCase().contains('securityerror'),
        );
      });
    });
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
      expect(mic.failure, MicrophoneError.other);
      capture.failStart = false;
      await mic.retryPermission();
      expect(mic.state, MicState.listening);
    });

    test('a recorder error that names a denied permission keeps draw-only mode', () async {
      final capture = FakeCapture()
        ..failStart = true
        ..startError = PlatformException(code: 'record', message: 'NotAllowedError: Permission denied');
      final mic = MicrophoneController(capture);
      await mic.open();
      expect(mic.state, MicState.permissionDenied);
      expect(mic.failure, isNull);
    });

    test('a missing device is reported with its own failure', () async {
      final capture = FakeCapture()
        ..failStart = true
        ..startError = PlatformException(code: 'no_input_device');
      final mic = MicrophoneController(capture);
      await mic.open();
      expect(mic.state, MicState.failed);
      expect(mic.failure, MicrophoneError.noInputDevice);
    });

    test('an unrecognized error is the generic failure and Retry starts the recorder again', () async {
      final capture = FakeCapture()
        ..failStart = true
        ..startError = PlatformException(code: 'record', message: 'NotReadableError: Could not start audio source');
      final mic = MicrophoneController(capture);
      await mic.open();
      expect(mic.state, MicState.failed);
      expect(mic.failure, MicrophoneError.other);
      capture.failStart = false;
      await mic.retryPermission();
      expect(mic.state, MicState.listening);
      expect(mic.failure, isNull);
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

class _BadToString {
  @override
  String toString() => throw StateError('no text');
}
