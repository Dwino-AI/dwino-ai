import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/speech/speech_pipeline.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

/// A synthesiser that takes [synthMs] per chunk, fails for chunks in [failing], and records when each starts.
class _Synth implements SpeechSynthesizer {
  final Set<int> failing;
  final int synthMs;
  final void Function(int chunk) onStart;
  _Synth(this.failing, this.synthMs, this.onStart);

  @override
  Future<SynthesizedChunk> synthesize(String chunk) async {
    final i = int.parse(chunk.substring(1));
    onStart(i);
    await Future<void>.delayed(Duration(milliseconds: synthMs));
    if (failing.contains(i)) throw StateError('synthesis failed');
    return SynthesizedChunk(wav: Uint8List.fromList([i]), duration: Duration(milliseconds: 100));
  }

  @override
  void cancel() {}
}

class _Player implements ChunkPlayer {
  final int playMs;
  final void Function(int chunk) onPlay;
  final void Function() onEnd;
  _Player(this.playMs, this.onPlay, this.onEnd);

  @override
  Future<void> play(SynthesizedChunk chunk) async {
    onPlay(chunk.wav.single);
    await Future<void>.delayed(Duration(milliseconds: playMs));
    onEnd();
  }

  @override
  Future<void> stop() async {}
}

void main() {
  // Feature: dwino-ai-platform, Property 20: Speech pipeline is sequential with depth-one prefetch and failure tolerance
  property('Feature: dwino-ai-platform, Property 20: chunks play in order without overlap, one ahead at most, and failed chunks show as captions', () {
    forAll(
      combine4(
        integer(min: 1, max: 8),
        list(integer(min: 0, max: 7), maxLength: 8),
        integer(min: 1, max: 300),
        integer(min: 1, max: 300),
      ),
      (v) {
        final (count, failList, synthMs, playMs) = v;
        final failing = failList.where((i) => i < count).toSet();
        final chunks = [for (var i = 0; i < count; i++) 'c$i'];

        fakeAsync((async) {
          final captionAt = <int, Duration>{}; // when each chunk's caption (or audio) began
          var active = 0;
          var maxActive = 0;
          final played = <int>[];
          final captions = <SpeechCaption?>[];
          final synthStarts = <(int chunk, Duration at)>[];
          String? captionAtPlay;
          final playedCaption = <int, String?>{};

          final pipeline = SpeechPipeline(
            synthesizer: _Synth(failing, synthMs, (i) => synthStarts.add((i, async.elapsed))),
            player: _Player(playMs, (i) {
              active++;
              if (active > maxActive) maxActive = active;
              played.add(i);
              playedCaption[i] = captionAtPlay;
            }, () => active--),
            onCaption: (c) {
              captions.add(c);
              if (c != null) {
                captionAt[int.parse(c.text.substring(1))] = async.elapsed;
                captionAtPlay = c.text;
              } else {
                captionAtPlay = null;
              }
            },
          );
          SpeechOutcome? outcome;
          pipeline.speak(chunks).then((o) => outcome = o);
          async.elapse(const Duration(minutes: 5));

          expect(outcome?.completed, isTrue);
          // Played in order, only the chunks that were synthesised, never two at once.
          expect(played, [
            for (var i = 0; i < count; i++)
              if (!failing.contains(i)) i,
          ]);
          expect(maxActive <= 1, isTrue);
          // Depth-one prefetch: chunk 0 starts at once, and chunk n+1 is synthesised as chunk n begins, never earlier.
          for (final (chunk, at) in synthStarts) {
            expect(at, chunk == 0 ? Duration.zero : captionAt[chunk - 1], reason: 'chunk $chunk');
          }
          expect(synthStarts.map((s) => s.$1), [for (var i = 0; i < count; i++) i]);
          // The caption is exactly the chunk that is playing, and every chunk (failed ones too) is shown in order.
          final shown = [
            for (final c in captions)
              if (c != null) c.text,
          ];
          expect(shown, chunks);
          for (final i in played) {
            expect(playedCaption[i], 'c$i');
          }
          // A failed chunk is a forced caption, and captions are cleared between chunks.
          final forced = [
            for (final c in captions)
              if (c != null && c.forced) c.text,
          ];
          expect(forced, [for (final i in failing.toList()..sort()) 'c$i']);
          expect(captions.last, isNull);
        });
      },
    );
  });

  property(
    'Feature: dwino-ai-platform, Property 20: a failed chunk is shown for 60 ms per character, at least 1.2 s',
    () {
      forAll(integer(min: 1, max: 80), (length) {
        final text = 'c${'x' * (length - 1)}';
        final d = captionOnlyDuration(text);
        expect(d.inMilliseconds, length * 60 < 1200 ? 1200 : length * 60);
      });
    },
  );
}
