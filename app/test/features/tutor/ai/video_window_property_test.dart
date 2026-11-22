import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/tutor/ai/context_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

// How an older turn's transcript is (not) available when the request is built.
enum _T { stored, arrivesInTime, arrivesLate, neverComes, failed }

void main() {
  final kinds = list(constantFrom(_T.values), minLength: 1, maxLength: 16);

  // Feature: dwino-ai-platform, Property 13: Video window and transcript substitution
  property('Feature: dwino-ai-platform, Property 13: the newest turns are video, older ones their transcript or the placeholder', () {
    forAll(combine2(kinds, integer(min: 1, max: 10)), (v) async {
      final (ts, window) = v;
      final entries = [
        for (var i = 0; i < ts.length; i++)
          StudentEntry(
            seq: i + 1,
            video: VideoPart(Uint8List.fromList([i]), mimeType: 'video/mp4', duration: const Duration(seconds: 1)),
            transcript: ts[i] == _T.stored ? 'stored-$i' : null,
            transcriptStatus: switch (ts[i]) {
              _T.stored => TranscriptStatus.done,
              _T.failed => TranscriptStatus.failed,
              _ => TranscriptStatus.pending,
            },
          ),
      ];
      final builder = ContextBuilder(
        transcriptWait: const Duration(milliseconds: 30),
        awaitTranscript: (seq) async {
          switch (ts[seq - 1]) {
            case _T.arrivesInTime:
              return 'arrived-${seq - 1}';
            case _T.arrivesLate:
              await Future<void>.delayed(const Duration(milliseconds: 150));
              return 'late-${seq - 1}';
            default:
              return null;
          }
        },
      );
      final prompt = await builder.build(
        ContextInput(locale: 'en', personalWorkspace: true, history: entries, videoWindow: window),
      );

      // One user turn per Student_Turn, in order.
      expect(prompt.turns, hasLength(ts.length));
      final videos = <int>[];
      for (var i = 0; i < ts.length; i++) {
        final parts = prompt.turns[i].parts;
        expect(prompt.turns[i].fromModel, isFalse);
        final video = parts.whereType<VideoPart>().toList();
        if (video.isNotEmpty) videos.add(video.single.bytes.single);
        final isVideo = i >= ts.length - window;
        expect(video.length, isVideo ? 1 : 0, reason: 'turn $i of ${ts.length}, window $window');
        if (!isVideo) {
          final text = parts.whereType<TextPart>().map((p) => p.text).join('\n');
          final expected = switch (ts[i]) {
            _T.stored => 'stored-$i',
            _T.arrivesInTime => 'arrived-$i',
            _ => null, // late, never or failed: the placeholder
          };
          if (expected != null) {
            expect(text, contains(expected));
          } else {
            expect(text, kUntranscribedPlaceholder);
          }
        }
      }
      // At most the window as video, and they are exactly the newest turns in order.
      expect(videos.length, ts.length < window ? ts.length : window);
      expect(videos, [for (var i = ts.length - videos.length; i < ts.length; i++) i]);
    });
  });

  property('Feature: dwino-ai-platform, Property 13: the window never exceeds the model limit of 10', () {
    forAll(combine2(integer(min: 1, max: 20), integer(min: 1, max: 30)), (v) async {
      final (count, window) = v;
      final entries = [
        for (var i = 0; i < count; i++)
          StudentEntry(
            seq: i + 1,
            video: VideoPart(Uint8List(1), mimeType: 'video/mp4', duration: const Duration(seconds: 1)),
            transcript: 't$i',
          ),
      ];
      final prompt = await const ContextBuilder().build(
        ContextInput(locale: 'en', personalWorkspace: true, history: entries, videoWindow: window),
      );
      final videos = prompt.turns.expand((t) => t.parts).whereType<VideoPart>().length;
      expect(videos <= kMaxVideoWindow, isTrue);
    });
  });
}
