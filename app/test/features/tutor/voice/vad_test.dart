import 'dart:typed_data';

import 'package:dwino_ai/core/utils/idle_resource.dart';
import 'package:dwino_ai/features/tutor/voice/silero_input.dart';
import 'package:dwino_ai/features/tutor/voice/silero_speech_gate.dart';
import 'package:dwino_ai/features/tutor/voice/silero_vad.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeModel implements VadModel {
  final List<double> script;
  int calls = 0;
  int resets = 0;
  bool disposed = false;
  final List<List<double>> seen = [];
  _FakeModel(this.script);
  @override
  Future<double> probability(Float32List window) async {
    seen.add(window.toList());
    return script[calls++ % script.length];
  }

  @override
  Future<void> reset() async => resets++;
  @override
  Future<void> dispose() async => disposed = true;
}

// 512 samples at 16 kHz is 32 ms.
SpeechEvent? _feed(SileroSpeechGate g, double p, int windows, [List<SpeechEvent>? out]) {
  SpeechEvent? last;
  for (var i = 0; i < windows; i++) {
    final e = g.accept(p);
    if (e != null) {
      out?.add(e);
      last = e;
    }
  }
  return last;
}

void main() {
  group('SileroSpeechGate', () {
    test('negative threshold is max(threshold - 0.15, 0.01)', () {
      expect(SileroSpeechGate().negativeThreshold, closeTo(0.35, 1e-9));
      expect(SileroSpeechGate(threshold: 0.1).negativeThreshold, 0.01);
    });

    test('speech starts after 250 ms of voiced windows, not before', () {
      final g = SileroSpeechGate();
      final events = <SpeechEvent>[];
      _feed(g, 0.9, 7, events); // 7 * 32 ms = 224 ms
      expect(events, isEmpty);
      _feed(g, 0.9, 1, events); // 256 ms
      expect(events.single, isA<SpeechStart>());
      expect(events.single.sample, 0);
    });

    test('a short blip below the minimum speech never starts a turn', () {
      final g = SileroSpeechGate();
      final events = <SpeechEvent>[];
      _feed(g, 0.9, 4, events);
      _feed(g, 0.05, 4, events); // below the negative threshold: the run is forgotten
      _feed(g, 0.9, 4, events);
      expect(events, isEmpty);
    });

    test('the end comes only after 1000 ms below the negative threshold, and names where silence began', () {
      final g = SileroSpeechGate();
      final events = <SpeechEvent>[];
      _feed(g, 0.9, 10, events);
      _feed(g, 0.1, 30, events); // 960 ms
      expect(events.whereType<SpeechEnd>(), isEmpty);
      _feed(g, 0.1, 1, events); // 992 ms
      expect(events.whereType<SpeechEnd>(), isEmpty);
      _feed(g, 0.1, 1, events); // 1024 ms
      final end = events.whereType<SpeechEnd>().single;
      expect(end.sample, 10 * 512);
      expect(g.triggered, isFalse);
    });

    test('speech resuming cancels the pending end', () {
      final g = SileroSpeechGate();
      final events = <SpeechEvent>[];
      _feed(g, 0.9, 10, events);
      _feed(g, 0.1, 20, events);
      _feed(g, 0.9, 1, events);
      _feed(g, 0.1, 31, events);
      expect(events.whereType<SpeechEnd>(), isEmpty);
    });

    test('probabilities between the thresholds neither end nor start', () {
      final g = SileroSpeechGate();
      final events = <SpeechEvent>[];
      _feed(g, 0.9, 10, events);
      _feed(g, 0.4, 100, events); // 0.35 <= p < 0.5
      expect(events.whereType<SpeechEnd>(), isEmpty);
      expect(g.triggered, isTrue);
    });
  });

  group('SileroInput', () {
    test('each input is the previous 64 samples then the 512 new ones', () {
      final framing = SileroInput();
      Float32List window(int base) => Float32List.fromList([for (var i = 0; i < 512; i++) (base + i).toDouble()]);
      final w1 = window(0), w2 = window(1000);
      final first = framing.frame(w1).toList();
      expect(first.sublist(0, 64), everyElement(0));
      expect(first.sublist(64), w1);
      framing.commit();
      final second = framing.frame(w2).toList();
      expect(second.sublist(0, 64), w1.sublist(512 - 64));
      expect(second.sublist(64), w2);
      expect(second.length, 576);
    });
  });

  group('VadPipeline', () {
    test('windows are copied, processed in order and produce events', () async {
      final model = _FakeModel([0.9]);
      final pipeline = VadPipeline(model: model, gate: SileroSpeechGate());
      final events = <SpeechEvent>[];
      pipeline.events.listen(events.add);
      final shared = Float32List(512);
      for (var i = 0; i < 8; i++) {
        shared.fillRange(0, 512, i.toDouble());
        pipeline.add(shared); // the caller reuses its buffer
      }
      await pipeline.drain();
      expect(model.seen.map((w) => w.first), [0, 1, 2, 3, 4, 5, 6, 7]);
      await Future<void>.delayed(Duration.zero);
      expect(events.single, isA<SpeechStart>());
      expect(pipeline.pending, 0);
    });

    test('reset clears the gate and the model state', () async {
      final model = _FakeModel([0.9]);
      final gate = SileroSpeechGate();
      final pipeline = VadPipeline(model: model, gate: gate);
      for (var i = 0; i < 8; i++) {
        pipeline.add(Float32List(512));
      }
      await pipeline.drain();
      expect(gate.triggered, isTrue);
      await pipeline.reset();
      expect(gate.triggered, isFalse);
      expect(model.resets, 1);
    });
  });

  group('IdleResource', () {
    test('is created once, released 60 s after the last user, and created again afterwards', () {
      fakeAsync((async) {
        var created = 0, disposed = 0;
        final r = IdleResource<int>(create: () async => ++created, dispose: (_) async => disposed++);
        r.acquire();
        r.acquire();
        async.flushMicrotasks();
        expect(created, 1);
        r.release();
        async.elapse(const Duration(seconds: 90));
        expect(disposed, 0); // one user is left
        r.release();
        async.elapse(const Duration(seconds: 59));
        expect(disposed, 0);
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(disposed, 1);
        r.acquire();
        async.flushMicrotasks();
        expect(created, 2);
      });
    });

    test('a user returning within 60 s keeps the resource', () {
      fakeAsync((async) {
        var disposed = 0;
        final r = IdleResource<int>(create: () async => 1, dispose: (_) async => disposed++);
        r.acquire();
        r.release();
        async.elapse(const Duration(seconds: 30));
        r.acquire();
        async.elapse(const Duration(minutes: 5));
        expect(disposed, 0);
      });
    });

    test('a failed creation is tried again', () async {
      var attempts = 0;
      final r = IdleResource<int>(
        create: () async => ++attempts == 1 ? throw StateError('x') : attempts,
        dispose: (_) async {},
      );
      await expectLater(r.acquire(), throwsStateError);
      expect(await r.acquire(), 2);
    });
  });
}
