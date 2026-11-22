import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/tutor/capture/quality_ladder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  const ceiling = 921600;
  // Sizes around the ceiling so every branch is exercised.
  final size = integer(min: ceiling - 50000, max: ceiling + 50000);

  // Feature: dwino-ai-platform, Property 12: Encoder quality ladder meets the size ceiling
  property(
    'Feature: dwino-ai-platform, Property 12: tiers in order, once each, first fit wins, never above the ceiling',
    () {
      forAll(combine3(size, size, size), (v) async {
        final sizes = {EncoderTier.t0: v.$1, EncoderTier.t1: v.$2, EncoderTier.t2: v.$3};
        final tried = <EncoderTier>[EncoderTier.t0]; // T0 was encoded while the turn was captured
        final result = await QualityLadder.run(
          firstResult: Uint8List(v.$1),
          ceilingBytes: ceiling,
          reencode: (tier) async {
            tried.add(tier.tier);
            return Uint8List(sizes[tier.tier]!);
          },
        );

        // Tried in order, each at most once.
        expect(tried, EncoderTier.values.take(tried.length).toList());
        expect(tried.toSet().length, tried.length);

        final firstFit = [
          EncoderTier.t0,
          EncoderTier.t1,
          EncoderTier.t2,
        ].where((t) => sizes[t]! <= ceiling).firstOrNull;
        if (firstFit == null) {
          expect(result, isNull); // not sent
          expect(tried, [EncoderTier.t0, EncoderTier.t1, EncoderTier.t2]);
        } else {
          expect(result!.tier.tier, firstFit);
          expect(result.bytes.length, lessThanOrEqualTo(ceiling));
          // A payload that fits is never re-encoded: nothing after the winning tier was tried.
          expect(tried.last, firstFit);
        }
      });
    },
  );
}
