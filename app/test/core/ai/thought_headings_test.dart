import 'package:dwino_ai/core/ai/thought_headings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reports a heading once its closing marker has arrived, whatever the chunking', () {
    final h = ThoughtHeadings();
    expect(h.add('**Plan'), isEmpty);
    expect(h.add('ning the next'), isEmpty);
    expect(h.add(' step**\n\nThe student'), ['Planning the next step']);
    expect(h.add(' drew a line with **bold** words.\n\n**Checking the answer**\n\nMore.'), ['Checking the answer']);
    expect(h.add(' Still the same thought.'), isEmpty);
  });

  test('a heading is reported once and bold words inside a sentence are not headings', () {
    final h = ThoughtHeadings();
    expect(h.add('Some **bold** text\n'), isEmpty);
    expect(h.add('**Only heading**'), ['Only heading']);
    expect(h.add('\nbody'), isEmpty);
  });
}
