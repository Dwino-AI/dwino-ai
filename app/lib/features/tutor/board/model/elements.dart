// Immutable board elements (Requirement 21). Tutor elements store source, never rasters. Pure Dart.
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';

enum Origin { student, tutor }

/// A computed landmark position on a plot.
final class Marker {
  final Pt at;
  final String label;
  const Marker(this.at, this.label);

  @override
  bool operator ==(Object other) => other is Marker && other.at == at && other.label == label;

  @override
  int get hashCode => Object.hash(at, label);

  Map<String, Object?> toJson() => {'x': at.x, 'y': at.y, 'l': label};

  static Marker? fromJson(Object? json) {
    if (json is! Map) return null;
    final x = json['x'], y = json['y'], l = json['l'];
    if (x is! num || y is! num || l is! String) return null;
    return Marker(Pt(x.toDouble(), y.toDouble()), l);
  }
}

/// The kind names used in stored JSON and in the Tutor registry.
enum ElementType { stroke, text, math, svg, plot, landmark }

sealed class BoardElement {
  const BoardElement();
  String get id;
  Origin get origin;
  ElementType get type;

  /// Bounding box in board units.
  BRect get bounds;

  /// A copy placed at [rect]. Strokes and landmarks cannot be re-placed and return themselves.
  BoardElement withRect(BRect rect) => this;

  /// Whether [withRect] changes the element.
  bool get hasRect => true;

  Map<String, Object?> toJson();

  static BoardElement? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      final kind = json['k'];
      final id = json['id'];
      if (id is! String || id.isEmpty) return null;
      final origin = json['o'] == 1 ? Origin.tutor : Origin.student;
      switch (kind) {
        case 'stroke':
          final p = json['p'];
          if (p is! List || p.length.isOdd) return null;
          final points = <Pt>[
            for (var i = 0; i < p.length; i += 2) Pt((p[i] as num).toDouble(), (p[i + 1] as num).toDouble()),
          ];
          return InkStroke(
            id: id,
            origin: origin,
            points: points,
            argb: json['c'] as int,
            width: (json['w'] as num).toDouble(),
          );
        case 'text':
          return TextElement(
            id: id,
            origin: origin,
            rect: _rect(json['r'])!,
            text: json['t'] as String,
            size: (json['s'] as num).toDouble(),
            argb: json['c'] as int,
          );
        case 'math':
          return MathElement(
            id: id,
            origin: origin,
            rect: _rect(json['r'])!,
            latex: json['t'] as String,
            size: (json['s'] as num).toDouble(),
            argb: json['c'] as int,
          );
        case 'svg':
          return SvgElement(id: id, origin: origin, rect: _rect(json['r'])!, svg: json['t'] as String);
        case 'plot':
          return PlotElement(
            id: id,
            origin: origin,
            rect: _rect(json['r'])!,
            expression: json['e'] as String,
            xMin: (json['x0'] as num).toDouble(),
            xMax: (json['x1'] as num).toDouble(),
            yMin: (json['y0'] as num?)?.toDouble(),
            yMax: (json['y1'] as num?)?.toDouble(),
            argb: json['c'] as int,
            label: json['l'] as String?,
            extra: [
              for (final raw in (json['ex'] as List? ?? const []))
                ?PlotSeries.fromJson(raw),
            ],
          );
        case 'landmark':
          final markers = <Marker>[];
          for (final m in json['m'] as List) {
            final marker = Marker.fromJson(m);
            if (marker == null) return null;
            markers.add(marker);
          }
          return LandmarkElement(
            id: id,
            origin: origin,
            targetId: json['t'] as String,
            name: json['n'] as String,
            markers: markers,
            argb: json['c'] as int,
          );
      }
    } on Object {
      return null; // a malformed element is dropped by the caller
    }
    return null;
  }
}

List<double> _rectJson(BRect r) => [r.left, r.top, r.right, r.bottom];

BRect? _rect(Object? json) {
  if (json is! List || json.length != 4) return null;
  return BRect.fromLTRB(
    (json[0] as num).toDouble(),
    (json[1] as num).toDouble(),
    (json[2] as num).toDouble(),
    (json[3] as num).toDouble(),
  );
}

bool _samePoints(List<Pt> a, List<Pt> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final class InkStroke extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final List<Pt> points;
  final int argb;
  final double width;
  const InkStroke({
    required this.id,
    required this.origin,
    required this.points,
    required this.argb,
    required this.width,
  });

  @override
  ElementType get type => ElementType.stroke;

  @override
  bool get hasRect => false;

  @override
  BRect get bounds {
    if (points.isEmpty) return const BRect.fromLTRB(0, 0, 0, 0);
    var l = points.first.x, r = l, t = points.first.y, b = t;
    for (final p in points) {
      if (p.x < l) l = p.x;
      if (p.x > r) r = p.x;
      if (p.y < t) t = p.y;
      if (p.y > b) b = p.y;
    }
    return BRect.fromLTRB(l, t, r, b);
  }

  InkStroke copyWith({String? id, List<Pt>? points}) =>
      InkStroke(id: id ?? this.id, origin: origin, points: points ?? this.points, argb: argb, width: width);

  @override
  Map<String, Object?> toJson() => {
    'k': 'stroke',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    'p': [for (final p in points) ...[p.x, p.y]],
    'c': argb,
    'w': width,
  };

  @override
  bool operator ==(Object other) =>
      other is InkStroke &&
      other.id == id &&
      other.origin == origin &&
      other.argb == argb &&
      other.width == width &&
      _samePoints(other.points, points);

  @override
  int get hashCode => Object.hash(id, origin, argb, width, points.length);
}

final class TextElement extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final BRect rect;
  final String text;
  final double size;
  final int argb;
  const TextElement({
    required this.id,
    required this.origin,
    required this.rect,
    required this.text,
    required this.size,
    required this.argb,
  });

  @override
  ElementType get type => ElementType.text;

  @override
  BRect get bounds => rect;

  @override
  BoardElement withRect(BRect rect) => TextElement(id: id, origin: origin, rect: rect, text: text, size: size, argb: argb);

  @override
  Map<String, Object?> toJson() => {
    'k': 'text',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    'r': _rectJson(rect),
    't': text,
    's': size,
    'c': argb,
  };

  @override
  bool operator ==(Object other) =>
      other is TextElement &&
      other.id == id &&
      other.origin == origin &&
      other.rect == rect &&
      other.text == text &&
      other.size == size &&
      other.argb == argb;

  @override
  int get hashCode => Object.hash(id, origin, rect, text, size, argb);
}

final class MathElement extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final BRect rect;
  final String latex;
  final double size;
  final int argb;
  const MathElement({
    required this.id,
    required this.origin,
    required this.rect,
    required this.latex,
    required this.size,
    required this.argb,
  });

  @override
  ElementType get type => ElementType.math;

  @override
  BRect get bounds => rect;

  @override
  BoardElement withRect(BRect rect) => MathElement(id: id, origin: origin, rect: rect, latex: latex, size: size, argb: argb);

  @override
  Map<String, Object?> toJson() => {
    'k': 'math',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    'r': _rectJson(rect),
    't': latex,
    's': size,
    'c': argb,
  };

  @override
  bool operator ==(Object other) =>
      other is MathElement &&
      other.id == id &&
      other.origin == origin &&
      other.rect == rect &&
      other.latex == latex &&
      other.size == size &&
      other.argb == argb;

  @override
  int get hashCode => Object.hash(id, origin, rect, latex, size, argb);
}

final class SvgElement extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final BRect rect;
  final String svg;
  const SvgElement({required this.id, required this.origin, required this.rect, required this.svg});

  @override
  ElementType get type => ElementType.svg;

  @override
  BRect get bounds => rect;

  @override
  BoardElement withRect(BRect rect) => SvgElement(id: id, origin: origin, rect: rect, svg: svg);

  @override
  Map<String, Object?> toJson() => {
    'k': 'svg',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    'r': _rectJson(rect),
    't': svg,
  };

  @override
  bool operator ==(Object other) =>
      other is SvgElement && other.id == id && other.origin == origin && other.rect == rect && other.svg == svg;

  @override
  int get hashCode => Object.hash(id, origin, rect, svg);
}

/// One function drawn on a plot. [argb] is a palette code, like every board colour.
final class PlotSeries {
  final String expression;
  final int argb;
  final String? label;
  const PlotSeries({required this.expression, required this.argb, this.label});

  Map<String, Object?> toJson() => {'e': expression, 'c': argb, if (label != null) 'l': label};

  static PlotSeries? fromJson(Object? json) {
    if (json is! Map) return null;
    final e = json['e'], c = json['c'], l = json['l'];
    if (e is! String || c is! int) return null;
    return PlotSeries(expression: e, argb: c, label: l is String ? l : null);
  }

  @override
  bool operator ==(Object other) =>
      other is PlotSeries && other.expression == expression && other.argb == argb && other.label == label;

  @override
  int get hashCode => Object.hash(expression, argb, label);
}

/// A plot of one or more functions of x on shared axes. [expression], [argb] and [label] describe the first
/// function; [extra] holds the others, so a plot of one function stores exactly what it always did.
final class PlotElement extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final BRect rect;
  final String expression;
  final double xMin;
  final double xMax;
  final double? yMin;
  final double? yMax;
  final int argb;
  final String? label;
  final List<PlotSeries> extra;
  const PlotElement({
    required this.id,
    required this.origin,
    required this.rect,
    required this.expression,
    required this.xMin,
    required this.xMax,
    this.yMin,
    this.yMax,
    required this.argb,
    this.label,
    this.extra = const [],
  });

  @override
  ElementType get type => ElementType.plot;

  @override
  BRect get bounds => rect;

  /// Every function of the plot, the first one first.
  List<PlotSeries> get series => [PlotSeries(expression: expression, argb: argb, label: label), ...extra];

  @override
  BoardElement withRect(BRect rect) => PlotElement(
    id: id,
    origin: origin,
    rect: rect,
    expression: expression,
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    argb: argb,
    label: label,
    extra: extra,
  );

  @override
  Map<String, Object?> toJson() => {
    'k': 'plot',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    'r': _rectJson(rect),
    'e': expression,
    'x0': xMin,
    'x1': xMax,
    if (yMin != null) 'y0': yMin,
    if (yMax != null) 'y1': yMax,
    'c': argb,
    if (label != null) 'l': label,
    if (extra.isNotEmpty) 'ex': [for (final s in extra) s.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is PlotElement &&
      other.id == id &&
      other.origin == origin &&
      other.rect == rect &&
      other.expression == expression &&
      other.xMin == xMin &&
      other.xMax == xMax &&
      other.yMin == yMin &&
      other.yMax == yMax &&
      other.argb == argb &&
      other.label == label &&
      other.extra.length == extra.length &&
      Iterable<int>.generate(extra.length).every((i) => extra[i] == other.extra[i]);

  @override
  int get hashCode => Object.hash(id, origin, rect, expression, xMin, xMax, yMin, yMax, argb, label, extra.length);
}

/// Computed markers on another Tutor element. The markers are computed on the device from [name].
final class LandmarkElement extends BoardElement {
  @override
  final String id;
  @override
  final Origin origin;
  final String targetId;
  final String name;
  final List<Marker> markers;
  final int argb;
  const LandmarkElement({
    required this.id,
    required this.origin,
    required this.targetId,
    required this.name,
    required this.markers,
    required this.argb,
  });

  @override
  ElementType get type => ElementType.landmark;

  @override
  bool get hasRect => false;

  @override
  BRect get bounds {
    if (markers.isEmpty) return const BRect.fromLTRB(0, 0, 0, 0);
    var l = markers.first.at.x, r = l, t = markers.first.at.y, b = t;
    for (final m in markers) {
      if (m.at.x < l) l = m.at.x;
      if (m.at.x > r) r = m.at.x;
      if (m.at.y < t) t = m.at.y;
      if (m.at.y > b) b = m.at.y;
    }
    return BRect.fromLTRB(l, t, r, b);
  }

  @override
  Map<String, Object?> toJson() => {
    'k': 'landmark',
    'id': id,
    'o': origin == Origin.tutor ? 1 : 0,
    't': targetId,
    'n': name,
    'm': [for (final m in markers) m.toJson()],
    'c': argb,
  };

  @override
  bool operator ==(Object other) =>
      other is LandmarkElement &&
      other.id == id &&
      other.origin == origin &&
      other.targetId == targetId &&
      other.name == name &&
      other.argb == argb &&
      other.markers.length == markers.length &&
      Iterable<int>.generate(markers.length).every((i) => markers[i] == other.markers[i]);

  @override
  int get hashCode => Object.hash(id, origin, targetId, name, argb, markers.length);
}
