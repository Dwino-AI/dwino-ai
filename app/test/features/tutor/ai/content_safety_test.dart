import 'package:dwino_ai/features/tutor/ai/latex_policy.dart';
import 'package:dwino_ai/features/tutor/ai/svg_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SVG', () {
    test('keeps shapes and text, drops scripts, handlers, images, foreignObject and external references', () {
      const dirty = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10" onload="x()">
  <script>alert(1)</script>
  <foreignObject><div>hi</div></foreignObject>
  <image href="http://evil/x.png"/>
  <use href="#a"/>
  <circle cx="5" cy="5" r="2" fill="red" onclick="x()"/>
  <rect x="0" y="0" width="3" height="3" fill="url(http://evil/g)"/>
  <text x="1" y="2">A</text>
</svg>''';
      // A generous budget: this test is about what is removed, and the 100 ms limit is tested on its own. A cold, busy
      // test machine can exceed 100 ms on the first parse.
      final out = sanitizeSvg(dirty, budget: const Duration(seconds: 10))!;
      expect(out, contains('<circle'));
      expect(out, contains('<text'));
      expect(out, contains('>A<'));
      for (final bad in ['script', 'foreignObject', '<image', '<use', 'onload', 'onclick', 'evil', 'alert']) {
        expect(out, isNot(contains(bad)), reason: bad);
      }
    });

    test('an SVG that takes longer than its budget is skipped', () {
      expect(sanitizeSvg('<svg><circle r="1"/></svg>', budget: const Duration(microseconds: -1)), isNull);
    });
    test('rejects oversize, malformed, non-svg roots and too many elements', () {
      expect(sanitizeSvg('<svg>${' ' * (kMaxSvgBytes + 1)}</svg>'), isNull);
      expect(sanitizeSvg('<svg><g></svg>'), isNull);
      expect(sanitizeSvg('<html/>'), isNull);
      expect(sanitizeSvg('<svg>${'<g/>' * (kMaxSvgElements + 5)}</svg>'), isNull);
    });
  });

  group('LaTeX', () {
    test('accepts ordinary notation', () {
      expect(allowLatex(r'\frac{a}{b} + \sqrt{x^2} = \int_0^1 x\,dx'), isTrue);
      expect(allowLatex(r'\begin{pmatrix} 1 & 0 \\ 0 & 1 \end{pmatrix}'), isTrue);
    });
    test('rejects commands outside the list, environments outside the list, oversize and parse errors', () {
      expect(allowLatex(r'\href{http://x}{y}'), isFalse);
      expect(allowLatex(r'\includegraphics{a}'), isFalse);
      expect(allowLatex(r'\def\a{b}'), isFalse);
      expect(allowLatex(r'\begin{verbatim}x\end{verbatim}'), isFalse);
      expect(allowLatex('x' * (kMaxLatexBytes + 1)), isFalse);
      expect(allowLatex(r'\frac{a}'), isFalse);
      expect(allowLatex(''), isFalse);
    });
  });
}
