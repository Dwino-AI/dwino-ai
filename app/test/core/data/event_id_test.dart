import 'package:dwino_ai/core/data/converters/event_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

void main() {
  // Feature: dwino-ai-platform, Property 23: Event identifiers are deterministic, ordered and unique
  property('Feature: dwino-ai-platform, Property 23: Identifiers are a pure function of the sequence number', () {
    forAll(integer(min: 0, max: EventId.maxSeq), (seq) {
      expect(EventId.meta(seq), EventId.meta(seq));
      expect(EventId.meta(seq).length, 10);
      expect(EventId.pattern.hasMatch(EventId.meta(seq)), isTrue);
      expect(EventId.parse(EventId.meta(seq)), (seq: seq, part: null));
    });
  });

  property('Feature: dwino-ai-platform, Property 23: Lexicographic order equals numeric order and distinct numbers give distinct ids', () {
    forAll(combine2(integer(min: 0, max: EventId.maxSeq), integer(min: 0, max: EventId.maxSeq)), (v) {
      final (a, b) = v;
      expect(EventId.meta(a).compareTo(EventId.meta(b)).sign, a.compareTo(b).sign);
      expect(EventId.meta(a) == EventId.meta(b), a == b);
    });
  });

  property('Feature: dwino-ai-platform, Property 23: Heavy parts sort after their metadata event and before the next sequence number', () {
    forAll(combine2(integer(min: 0, max: EventId.maxSeq - 1), integer(min: 0, max: EventId.maxPart - 1)), (v) {
      final (seq, part) = v;
      final heavy = EventId.heavy(seq, part);
      expect(EventId.pattern.hasMatch(heavy), isTrue);
      expect(EventId.parse(heavy), (seq: seq, part: part));
      expect(EventId.meta(seq).compareTo(heavy), lessThan(0));
      expect(heavy.compareTo(EventId.heavy(seq, part + 1)), lessThan(0));
      expect(heavy.compareTo(EventId.meta(seq + 1)), lessThan(0));
    });
  });

  test('out of range values are rejected and malformed ids do not parse', () {
    expect(() => EventId.meta(-1), throwsRangeError);
    expect(() => EventId.meta(EventId.maxSeq + 1), throwsRangeError);
    expect(() => EventId.heavy(1, 100), throwsRangeError);
    expect(EventId.parse('12'), isNull);
    expect(EventId.parse('0000000001-1'), isNull);
    expect(EventId.parse('abc'), isNull);
  });
}
