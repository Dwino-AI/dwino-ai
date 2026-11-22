// The encoder quality ladder (Requirement 23.3 to 23.5, Property 12). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';

/// The result of the ladder: the bytes that fit and the tier that produced them, or null when even the lowest
/// tier was too large.
typedef LadderResult = ({EncoderTierSpec tier, Uint8List bytes})?;

abstract final class QualityLadder {
  /// Tries the tiers in order, each at most once, and stops at the first result within [ceilingBytes].
  /// [firstResult] is the encode already made while the turn was captured (tier T0), so T0 is not encoded again.
  static Future<LadderResult> run({
    required Uint8List firstResult,
    required int ceilingBytes,
    required Future<Uint8List> Function(EncoderTierSpec tier) reencode,
    List<EncoderTierSpec> ladder = EncoderTierSpec.ladder,
  }) async {
    if (firstResult.length <= ceilingBytes) return (tier: ladder.first, bytes: firstResult);
    for (final tier in ladder.skip(1)) {
      final bytes = await reencode(tier);
      if (bytes.length <= ceilingBytes) return (tier: tier, bytes: bytes);
    }
    return null;
  }
}
