import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/blob_splitter.dart';
import 'package:dwino_ai/features/tutor/board/checkpoint_codec.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

BoardOp _op(int index, int kind, double a, double b, double c) {
  final id = 'e$index';
  final rect = BRect.fromXYWH(a * 1200, b * 900, 50 + c * 300, 40 + c * 200);
  return switch (kind % 8) {
    0 => AddStroke(
      InkStroke(
        id: id,
        origin: Origin.student,
        points: [Pt(a * 1600, b * 1200), Pt(c * 1600, a * 1200), Pt(b * 1600, c * 1200)],
        argb: 0,
        width: 4,
      ),
    ),
    1 => AddElement(
      TextElement(
        id: id,
        origin: Origin.tutor,
        rect: rect,
        text: 'h\u00e9llo "$index"\n\u2211',
        size: 10 + a * 30,
        argb: 0xff112233,
      ),
      turn: index,
    ),
    2 => AddElement(
      MathElement(id: id, origin: Origin.tutor, rect: rect, latex: r'\frac{a}{b}', size: 20, argb: 0),
      turn: index,
    ),
    3 => AddElement(
      SvgElement(id: id, origin: Origin.tutor, rect: rect, svg: '<svg><rect width="10" height="10"/></svg>'),
      turn: index,
    ),
    4 => AddElement(
      PlotElement(
        id: id,
        origin: Origin.tutor,
        rect: rect,
        expression: 'sin(x)',
        xMin: -a - 1,
        xMax: b + 1,
        yMin: c > 0.5 ? -2 : null,
        yMax: c > 0.5 ? 2 : null,
        argb: 0,
      ),
      turn: index,
    ),
    5 => AddElement(
      LandmarkElement(
        id: id,
        origin: Origin.tutor,
        targetId: 'e${index - 1}',
        name: 'roots',
        markers: [Marker(Pt(a * 1600, b * 1200), '(1, 0)')],
        argb: 0,
      ),
      turn: index,
    ),
    6 => RemoveElement('e${index - 1}'),
    _ => ReplaceStrokes(
      removedIds: ['e${index - 1}'],
      added: [
        InkStroke(
          id: '$id.0',
          origin: Origin.student,
          points: [Pt(a * 800, b * 600), Pt(a * 800 + 5, b * 600 + 5)],
          argb: 0,
          width: 4,
        ),
      ],
    ),
  };
}

void main() {
  final unit = float(min: 0, max: 1, nan: false, infinity: false);
  final ops = list(combine4(integer(min: 0, max: 7), unit, unit, unit), minLength: 0, maxLength: 40);
  final viewport = combine3(
    float(min: 1, max: 8, nan: false, infinity: false),
    float(min: 0, max: 1600, nan: false, infinity: false),
    float(min: 0, max: 1200, nan: false, infinity: false),
  );
  final partSize = integer(min: 64, max: 4096);

  // Feature: dwino-ai-platform, Property 6: Board snapshot round trip
  property('Feature: dwino-ai-platform, Property 6: encode, split, join and decode give an equivalent board', () {
    forAll(combine3(ops, viewport, partSize), (v) {
      var state = const BoardState.empty();
      for (var i = 0; i < v.$1.length; i++) {
        final (kind, a, b, c) = v.$1[i];
        state = state.apply(_op(i, kind, a, b, c));
      }
      final stored = StoredViewport(v.$2.$1, Pt(v.$2.$2, v.$2.$3));
      final bytes = CheckpointCodec.encodeSync(state, stored);

      final parts = BlobSplitter.split(bytes, maxPartBytes: v.$3);
      for (final p in parts) {
        expect(p.length, lessThanOrEqualTo(v.$3));
      }
      final joined = BlobSplitter.join([for (final p in parts) Uint8List.fromList(p)]);

      final back = CheckpointCodec.decodeSync(joined)!;
      expect(back.viewport, stored);
      expect(back.state.elements, state.elements); // element equality, same order
      expect(back.state.registry, state.registry);
      expect(back.state.revision, state.revision);
      expect(back.state.toJson(), state.toJson());
      // Registry holds only Tutor-created ids, and each one is on the board.
      for (final id in back.state.registry.keys) {
        expect(back.state.elementById(id)?.origin, Origin.tutor);
      }
    });
  });

  property(
    'Feature: dwino-ai-platform, Property 6: the checkpoint stays valid after further ops and a second round trip',
    () {
      forAll(combine2(ops, unit), (v) {
        var state = const BoardState.empty();
        for (var i = 0; i < v.$1.length; i++) {
          final (kind, a, b, c) = v.$1[i];
          state = state.apply(_op(i, kind, a, b, c));
        }
        final once = CheckpointCodec.decodeSync(CheckpointCodec.encodeSync(state, StoredViewport.initial))!;
        final twice = CheckpointCodec.decodeSync(CheckpointCodec.encodeSync(once.state, once.viewport))!;
        expect(twice.state.toJson(), state.toJson());
        // Continuing from the restored board behaves like continuing from the original.
        final next = _op(v.$1.length, 0, v.$2, v.$2, v.$2);
        expect(twice.state.apply(next).toJson()['elements'], state.apply(next).toJson()['elements']);
      });
    },
  );

  property('Feature: dwino-ai-platform, Property 6: damaged data decodes to null, never throws', () {
    forAll(list(integer(min: 0, max: 255), maxLength: 200), (bytes) {
      expect(CheckpointCodec.decodeSync(Uint8List.fromList(bytes)), isNull);
    });
  });
}
