// Sanitises Tutor SVG with an allow-list (Requirement 27.10). No scripts, event handlers, external references,
// embedded images or `foreignObject`; at most 64 KiB and 2 000 elements; skipped when it takes too long. Pure Dart.
import 'package:xml/xml.dart';

const int kMaxSvgBytes = 64 * 1024;
const int kMaxSvgElements = 2000;
const Duration kSvgBudget = Duration(milliseconds: 100);

/// Elements that may appear. Everything else (script, foreignObject, image, use, a, style, animate...) is dropped
/// with its children.
const Set<String> _elements = {
  'svg',
  'g',
  'defs',
  'path',
  'rect',
  'circle',
  'ellipse',
  'line',
  'polyline',
  'polygon',
  'text',
  'tspan',
  'linearGradient',
  'radialGradient',
  'stop',
  'clipPath',
  'marker',
  'title',
  'desc',
};

/// Attributes that may appear. Event handlers (`on...`) and references are never in this list.
const Set<String> _attributes = {
  'xmlns',
  'viewBox',
  'width',
  'height',
  'x',
  'y',
  'x1',
  'y1',
  'x2',
  'y2',
  'cx',
  'cy',
  'r',
  'rx',
  'ry',
  'd',
  'points',
  'fill',
  'stroke',
  'stroke-width',
  'stroke-linecap',
  'stroke-linejoin',
  'stroke-dasharray',
  'stroke-dashoffset',
  'stroke-opacity',
  'fill-opacity',
  'opacity',
  'fill-rule',
  'clip-rule',
  'transform',
  'font-size',
  'font-family',
  'font-weight',
  'font-style',
  'text-anchor',
  'dominant-baseline',
  'id',
  'offset',
  'stop-color',
  'stop-opacity',
  'gradientUnits',
  'gradientTransform',
  'x-delta',
  'dx',
  'dy',
  'preserveAspectRatio',
  'marker-start',
  'marker-mid',
  'marker-end',
  'markerWidth',
  'markerHeight',
  'refX',
  'refY',
  'orient',
  'clip-path',
  'version',
};

/// Attribute values that point outside the picture. `url(#id)` to an element of the same picture is fine.
final RegExp _externalRef = RegExp(
  r'(javascript:|data:|https?:|file:|//|@import|expression\(|url\(\s*(?!#)[^)])',
  caseSensitive: false,
);

/// The cleaned SVG, or null when it is rejected: too large, malformed, too many elements, or too slow to process.
String? sanitizeSvg(String svg, {Duration budget = kSvgBudget}) {
  if (svg.length > kMaxSvgBytes) return null;
  final watch = Stopwatch()..start();
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(svg);
  } on XmlException {
    return null;
  }
  final root = doc.rootElement;
  if (root.name.local != 'svg') return null;
  var count = 0;
  bool overBudget() => watch.elapsed > budget;

  XmlElement? clean(XmlElement e) {
    if (!_elements.contains(e.name.local)) return null;
    if (++count > kMaxSvgElements || overBudget()) throw const _Reject();
    final out = XmlElement(XmlName.parts(e.name.local));
    for (final a in e.attributes) {
      final name = a.name.local;
      if (!_attributes.contains(name) || (a.name.prefix != null && name != 'xmlns')) continue;
      if (_externalRef.hasMatch(a.value)) continue;
      out.attributes.add(XmlAttribute(XmlName.parts(name), a.value));
    }
    for (final child in e.children) {
      if (child is XmlElement) {
        final c = clean(child);
        if (c != null) out.children.add(c);
      } else if (child is XmlText &&
          (e.name.local == 'text' || e.name.local == 'tspan' || e.name.local == 'title' || e.name.local == 'desc')) {
        out.children.add(XmlText(child.value));
      }
    }
    return out;
  }

  try {
    final cleaned = clean(root);
    if (cleaned == null) return null;
    cleaned.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
    final result = cleaned.toXmlString();
    return overBudget() || result.length > kMaxSvgBytes ? null : result;
  } on _Reject {
    return null;
  }
}

class _Reject implements Exception {
  const _Reject();
}
