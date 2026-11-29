// The Tutor's tools: declarations sent to the model and the typed actions they decode into (Requirement 24, 26,
// 27.9, design "Tool schema"). Pure Dart. The Tutor has no tool that reaches the network, other users or other
// sessions, and no erase or clear tool.
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/text_edit.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';

/// Tool names, as the model calls them.
abstract final class ToolNames {
  static const writeText = 'write_text';
  static const writeMath = 'write_math';
  static const drawSvg = 'draw_svg';
  static const plotFunction = 'plot_function';
  static const markLandmarks = 'mark_landmarks';
  static const editElement = 'edit_element';
  static const removeElement = 'remove_element';
  static const pointAt = 'point_at';
  static const focusViewport = 'focus_viewport';
  static const updateSessionObservation = 'update_session_observation';
  static const updateMemory = 'update_memory';
  static const searchSessionObservations = 'search_session_observations';
  static const resumeExplanation = 'resume_explanation';
}

/// Limits on what one call may carry. Larger values are rejected, not truncated, so the model sees the failure.
abstract final class ToolLimits {
  static const int maxIdLength = 64;
  static const int maxText = 2000;
  static const int maxLatex = 2048; // Requirement 27.11
  static const int maxSvg = 64 * 1024; // Requirement 27.10
  static const int maxExpression = 256; // Requirement 27.12
  static const int maxSpeech = 1000;
  static const int maxSeries = 6;
  static const int maxLabel = 80;
  static const int maxEdits = 10;
  static const int maxEditText = 2000;
  static const int maxQuery = 200;
  static const double minTextSize = 12;
  static const double maxTextSize = 160;
  static const double defaultTextSize = 32;
  static const double defaultMathSize = 36;
  static const double minZoom = 1;
  static const double maxZoom = 8;
}

final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_\-]{1,64}$');

// --- Typed actions ---------------------------------------------------------------------------------------

/// A decoded tool call. [speech] is the optional accompanying speech, spoken while the action animates.
sealed class TutorAction {
  const TutorAction();
  String get name;
}

/// An action that draws or changes the board.
sealed class BoardAction extends TutorAction {
  final String? speech;
  const BoardAction(this.speech);
}

final class WriteText extends BoardAction {
  final String elementId;
  final Pt at;
  final String text;
  final double size;
  final BoardColor color;
  const WriteText({
    required this.elementId,
    required this.at,
    required this.text,
    required this.size,
    required this.color,
    String? speech,
  }) : super(speech);
  @override
  String get name => ToolNames.writeText;
}

final class WriteMath extends BoardAction {
  final String elementId;
  final Pt at;
  final String latex;
  final double size;
  final BoardColor color;
  const WriteMath({
    required this.elementId,
    required this.at,
    required this.latex,
    required this.size,
    required this.color,
    String? speech,
  }) : super(speech);
  @override
  String get name => ToolNames.writeMath;
}

final class DrawSvg extends BoardAction {
  final String elementId;
  final BRect rect;
  final String svg;
  const DrawSvg({required this.elementId, required this.rect, required this.svg, String? speech}) : super(speech);
  @override
  String get name => ToolNames.drawSvg;
}

/// One function of a plot call. [color] is null when the Tutor left it out and the plot picks one.
final class PlotSeriesSpec {
  final String expression;
  final BoardColor? color;
  final String? label;
  const PlotSeriesSpec({required this.expression, this.color, this.label});
}

final class PlotFunction extends BoardAction {
  final String elementId;
  final BRect rect;

  /// The first function, its colour and its legend label. [extra] holds the others, drawn on the same axes.
  final String expression;
  final double xMin;
  final double xMax;
  final double? yMin;
  final double? yMax;
  final BoardColor color;
  final String? label;
  final List<PlotSeriesSpec> extra;
  const PlotFunction({
    required this.elementId,
    required this.rect,
    required this.expression,
    required this.xMin,
    required this.xMax,
    this.yMin,
    this.yMax,
    required this.color,
    this.label,
    this.extra = const [],
    String? speech,
  }) : super(speech);
  @override
  String get name => ToolNames.plotFunction;
}

/// Markers computed on the device on the Tutor's plot [targetId] (Requirement 24.5).
final class MarkLandmarks extends BoardAction {
  final String targetId;
  final List<String> landmarks;
  final BoardColor color;
  const MarkLandmarks({required this.targetId, required this.landmarks, required this.color, String? speech})
    : super(speech);
  @override
  String get name => ToolNames.markLandmarks;

  /// The id of the marker element: deterministic, so the Tutor can remove it and a repeat is detected.
  String get elementId => '$targetId~${landmarks.join('+')}';
}

/// In-place change of a Tutor element: a new position or size, new content, or both. Content fields that do not
/// fit the element's type make the call invalid when applied.
final class EditTutorElement extends BoardAction {
  final String elementId;
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final String? text;
  final String? latex;
  final String? svg;
  final String? expression;

  /// Replaces every function of a plot.
  final List<PlotSeriesSpec>? expressions;
  final double? xMin;
  final double? xMax;
  final double? yMin;
  final double? yMax;
  final double? size;
  final BoardColor? color;
  const EditTutorElement({
    required this.elementId,
    this.x,
    this.y,
    this.width,
    this.height,
    this.text,
    this.latex,
    this.svg,
    this.expression,
    this.expressions,
    this.xMin,
    this.xMax,
    this.yMin,
    this.yMax,
    this.size,
    this.color,
    String? speech,
  }) : super(speech);
  @override
  String get name => ToolNames.editElement;

  bool get changesGeometry => x != null || y != null || width != null || height != null;
  bool get changesContent =>
      text != null ||
      latex != null ||
      svg != null ||
      expression != null ||
      expressions != null ||
      xMin != null ||
      xMax != null ||
      yMin != null ||
      yMax != null ||
      size != null ||
      color != null;
}

final class RemoveTutorElement extends BoardAction {
  final String elementId;
  const RemoveTutorElement({required this.elementId}) : super(null);
  @override
  String get name => ToolNames.removeElement;
}

/// A transient pointer at a point or at a Tutor element.
final class PointAt extends BoardAction {
  final Pt? at;
  final String? elementId;
  final String? label;
  const PointAt({this.at, this.elementId, this.label, String? speech}) : super(speech);
  @override
  String get name => ToolNames.pointAt;
}

/// Camera only: a centre, a rectangle or a Tutor element, with an optional zoom.
final class FocusViewport extends BoardAction {
  final Pt? center;
  final BRect? rect;
  final String? elementId;
  final double? zoom;
  const FocusViewport({this.center, this.rect, this.elementId, this.zoom}) : super(null);
  @override
  String get name => ToolNames.focusViewport;
}

final class UpdateSessionObservation extends TutorAction {
  final List<Edit> edits;
  const UpdateSessionObservation(this.edits);
  @override
  String get name => ToolNames.updateSessionObservation;
}

final class UpdateMemory extends TutorAction {
  final List<Edit> edits;
  const UpdateMemory(this.edits);
  @override
  String get name => ToolNames.updateMemory;
}

/// Search of older Session_Observations by content, date range or both (Requirement 25.9).
final class SearchSessionObservations extends TutorAction {
  final String? query;
  final DateTime? from;
  final DateTime? to;
  const SearchSessionObservations({this.query, this.from, this.to});
  @override
  String get name => ToolNames.searchSessionObservations;
}

final class ResumeExplanation extends TutorAction {
  const ResumeExplanation();
  @override
  String get name => ToolNames.resumeExplanation;
}

// --- Declarations ----------------------------------------------------------------------------------------

Map<String, Object?> _num(String description, {double? min, double? max}) => {
  'type': 'number',
  'description': description,
  'minimum': ?min,
  'maximum': ?max,
};

Map<String, Object?> _str(String description) => {'type': 'string', 'description': description};

final Map<String, Object?> _color = {
  'type': 'string',
  'enum': [for (final c in BoardColor.values) c.wire],
  'description': 'Colour name. Default ink (black on light boards, white on dark ones).',
};

final Map<String, Object?> _series = {
  'type': 'array',
  'minItems': 1,
  'maxItems': ToolLimits.maxSeries,
  'description':
      'The functions of x to draw on this plot: one item for a single function, several items for functions '
      'drawn together on shared axes.',
  'items': {
    'type': 'object',
    'properties': {
      'expression': _str('The expression in x, at most 256 characters, for example "x^2 - 4".'),
      'color': _color,
      'label': _str('Short legend label, for example "f" or "g".'),
    },
    'required': ['expression'],
  },
};

final Map<String, Object?> _speech = _str(
  'Optional words to say while this step is drawn. Keep it to one or two short sentences.',
);

final Map<String, Object?> _newId = _str(
  'A new id for the element you create, unique in this session (letters, digits, _ or -, up to 64 characters). '
  'Use it later to point at, edit or remove the element.',
);

final Map<String, Object?> _edits = {
  'type': 'array',
  'maxItems': ToolLimits.maxEdits,
  'description':
      'Targeted edits. Each old_text must appear exactly once in the current text. Use an empty old_text '
      'only when the text is blank.',
  'items': {
    'type': 'object',
    'properties': {'old_text': _str('Exact text to replace.'), 'new_text': _str('Replacement text.')},
    'required': ['old_text', 'new_text'],
  },
};

const String _coords = 'Board units: the board is 1600 wide and 1200 tall, origin at the top left, y grows downwards.';

/// The declarations of one Tutor request. [withMemory] adds `update_memory`, which exists only in sessions of the
/// Personal_Workspace (Requirement 26.4, 45.5). [withSearch] is false for the single follow-up after a search, so
/// a turn makes at most one follow-up request (Requirement 25.9).
List<ToolDeclaration> tutorTools({required bool withMemory, bool withSearch = true}) => [
  ToolDeclaration(
    name: ToolNames.writeText,
    description: 'Write plain text on the board. $_coords',
    parameters: {
      'element_id': _newId,
      'x': _num('Left edge.', min: 0, max: BoardSpec.width),
      'y': _num('Top edge.', min: 0, max: BoardSpec.height),
      'text': _str('The text.'),
      'size': _num('Font size in board units.', min: ToolLimits.minTextSize, max: ToolLimits.maxTextSize),
      'color': _color,
      'explanation_speech': _speech,
    },
    optional: const ['size', 'color', 'explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.writeMath,
    description: 'Write a formula given as LaTeX (math mode, without dollar signs). $_coords',
    parameters: {
      'element_id': _newId,
      'x': _num('Left edge.', min: 0, max: BoardSpec.width),
      'y': _num('Top edge.', min: 0, max: BoardSpec.height),
      'latex': _str('LaTeX source, at most 2048 characters.'),
      'size': _num('Font size in board units.', min: ToolLimits.minTextSize, max: ToolLimits.maxTextSize),
      'color': _color,
      'explanation_speech': _speech,
    },
    optional: const ['size', 'color', 'explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.drawSvg,
    description:
        'Draw a diagram given as SVG markup (shapes, paths and text only; no scripts, images or links). '
        'The SVG is scaled into the rectangle. $_coords',
    parameters: {
      'element_id': _newId,
      'x': _num('Left edge.', min: 0, max: BoardSpec.width),
      'y': _num('Top edge.', min: 0, max: BoardSpec.height),
      'width': _num('Width.', min: 1, max: BoardSpec.width),
      'height': _num('Height.', min: 1, max: BoardSpec.height),
      'svg': _str('SVG markup, at most 64 KiB.'),
      'explanation_speech': _speech,
    },
    optional: const ['explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.plotFunction,
    description:
        'Plot one or more functions y = f(x) on shared axes. The app computes every point; give only the '
        'expressions and the range. To compare functions or show where they cross, pass them all in ONE call as '
        'several items of expressions (separate plot calls get separate axes), then call mark_landmarks with '
        '"intersections" on the plot. Give each function a distinct colour and a short label. Allowed: '
        'numbers, x, pi, e, + - * / ^, parentheses and sin cos tan asin acos atan sinh cosh tanh sqrt cbrt abs ln '
        'log log2 exp floor ceil round sign. $_coords',
    parameters: {
      'element_id': _newId,
      'x': _num('Left edge of the plot area.', min: 0, max: BoardSpec.width),
      'y': _num('Top edge of the plot area.', min: 0, max: BoardSpec.height),
      'width': _num('Width of the plot area.', min: 20, max: BoardSpec.width),
      'height': _num('Height of the plot area.', min: 20, max: BoardSpec.height),
      'expressions': _series,
      'x_min': _num('Smallest x shown.'),
      'x_max': _num('Largest x shown.'),
      'y_min': _num('Smallest y shown. Leave out both y bounds to fit the curve.'),
      'y_max': _num('Largest y shown.'),
      'color': _color,
      'explanation_speech': _speech,
    },
    optional: const ['y_min', 'y_max', 'color', 'explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.markLandmarks,
    description:
        'Mark points of one of your plots. The app computes their positions; never work them out yourself. '
        'Except "intersections" (where the functions of a multi-function plot cross each other), the names refer '
        'to the first function. The marks get the id "<element_id>~<names joined by +>".',
    parameters: {
      'element_id': _str('Id of a plot you created.'),
      'landmarks': {
        'type': 'array',
        'minItems': 1,
        'maxItems': 4,
        'items': {
          'type': 'string',
          'enum': [
            'roots',
            'x_intercepts',
            'y_intercept',
            'intercepts',
            'maxima',
            'minima',
            'extrema',
            'vertex',
            'inflection_points',
            'intersections',
          ],
        },
      },
      'color': _color,
      'explanation_speech': _speech,
    },
    optional: const ['color', 'explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.editElement,
    description:
        'Change one of your elements in place: move or resize it, replace its content, or both. Give only '
        'the fields that change. You cannot edit the student\'s ink. $_coords',
    parameters: {
      'element_id': _str('Id of an element you created.'),
      'x': _num('New left edge.', min: 0, max: BoardSpec.width),
      'y': _num('New top edge.', min: 0, max: BoardSpec.height),
      'width': _num('New width (diagrams and plots).', min: 1, max: BoardSpec.width),
      'height': _num('New height (diagrams and plots).', min: 1, max: BoardSpec.height),
      'text': _str('New text (text elements).'),
      'latex': _str('New LaTeX (formulas).'),
      'svg': _str('New SVG (diagrams).'),
      'expressions': _series,
      'x_min': _num('New smallest x (plots).'),
      'x_max': _num('New largest x (plots).'),
      'y_min': _num('New smallest y (plots).'),
      'y_max': _num('New largest y (plots).'),
      'size': _num('New font size (text and formulas).', min: ToolLimits.minTextSize, max: ToolLimits.maxTextSize),
      'color': _color,
      'explanation_speech': _speech,
    },
    optional: const [
      'x', 'y', 'width', 'height', 'text', 'latex', 'svg', 'expressions', //
      'x_min', 'x_max', 'y_min', 'y_max', 'size', 'color', 'explanation_speech',
    ],
  ),
  ToolDeclaration(
    name: ToolNames.removeElement,
    description: 'Remove one of your elements. You cannot remove the student\'s ink.',
    parameters: {'element_id': _str('Id of an element you created.')},
  ),
  ToolDeclaration(
    name: ToolNames.pointAt,
    description: 'Show a short-lived pointer at a point or at one of your elements. $_coords',
    parameters: {
      'x': _num('Point x.', min: 0, max: BoardSpec.width),
      'y': _num('Point y.', min: 0, max: BoardSpec.height),
      'element_id': _str('Id of one of your elements, instead of x and y.'),
      'label': _str('Optional short label, at most 80 characters.'),
      'explanation_speech': _speech,
    },
    optional: const ['x', 'y', 'element_id', 'label', 'explanation_speech'],
  ),
  ToolDeclaration(
    name: ToolNames.focusViewport,
    description:
        'Move the camera without changing the board: to a centre point, a rectangle, or one of your '
        'elements. $_coords',
    parameters: {
      'x': _num('Centre x, or left edge when width and height are given.', min: 0, max: BoardSpec.width),
      'y': _num('Centre y, or top edge when width and height are given.', min: 0, max: BoardSpec.height),
      'width': _num('Rectangle width.', min: 1, max: BoardSpec.width),
      'height': _num('Rectangle height.', min: 1, max: BoardSpec.height),
      'element_id': _str('Id of one of your elements.'),
      'zoom': _num('Zoom from 1 (whole board) to 8.', min: ToolLimits.minZoom, max: ToolLimits.maxZoom),
    },
    optional: const ['x', 'y', 'width', 'height', 'element_id', 'zoom'],
  ),
  ToolDeclaration(
    name: ToolNames.updateSessionObservation,
    description:
        'Update your note on this session: at most two short paragraphs, 1200 characters, important '
        'observations only.',
    parameters: {'edits': _edits},
  ),
  if (withMemory)
    ToolDeclaration(
      name: ToolNames.updateMemory,
      description:
          'Update your record of this student across sessions (level, goals, preferences, confusions), at '
          'most 2000 characters. Never store personal information.',
      parameters: {'edits': _edits},
    ),
  if (withSearch)
    ToolDeclaration(
      name: ToolNames.searchSessionObservations,
      description:
          'Search your notes on earlier sessions of this workspace by content, by date or both. Use it only '
          'when you need older history.',
      parameters: {
        'query': _str('What to look for.'),
        'from': _str('Earliest date, YYYY-MM-DD.'),
        'to': _str('Latest date, YYYY-MM-DD.'),
      },
      optional: const ['query', 'from', 'to'],
    ),
  const ToolDeclaration(
    name: ToolNames.resumeExplanation,
    description: 'Continue the explanation that the student interrupted, from where it stopped.',
    parameters: {},
  ),
];

// --- Decoding --------------------------------------------------------------------------------------------

/// Why a call could not be decoded. Logged as a code only (Requirement 24.7, 27.15).
enum ToolDecodeError { unknownTool, missingArgument, badType, badValue, tooLong, badId }

/// The result of decoding one call: an action, or why it was rejected.
typedef DecodedCall = ({TutorAction? action, ToolDecodeError? error, String? detail});

final class _Reject implements Exception {
  final ToolDecodeError error;

  /// Which argument failed and how, e.g. `x: expected number, got String`. Never contains argument values.
  final String? detail;
  const _Reject(this.error, [this.detail]);
}

/// Models sometimes send a line break as the two characters backslash and n.
String _lineBreaks(String text) => text.replaceAll(r'\n', '\n');

String _typeName(Object? v) => v == null ? 'null' : v.runtimeType.toString();

/// Reads arguments strictly: wrong types are errors, never coerced, so a bad call cannot do something else.
final class _Args {
  final Map<String, Object?> raw;
  const _Args(this.raw);

  bool has(String key) => raw[key] != null;

  String str(String key, {int max = ToolLimits.maxText, bool allowEmpty = false}) {
    final v = raw[key];
    if (v == null) throw _Reject(ToolDecodeError.missingArgument, '$key: missing');
    if (v is! String) throw _Reject(ToolDecodeError.badType, '$key: expected string, got ${_typeName(v)}');
    if (v.length > max) throw _Reject(ToolDecodeError.tooLong, '$key: length ${v.length} > max $max');
    if (!allowEmpty && v.trim().isEmpty) throw _Reject(ToolDecodeError.badValue, '$key: empty');
    return v;
  }

  String? optStr(String key, {int max = ToolLimits.maxText}) => has(key) ? str(key, max: max) : null;

  String id(String key) {
    final v = str(key, max: ToolLimits.maxIdLength);
    if (!_idPattern.hasMatch(v)) throw _Reject(ToolDecodeError.badId, '$key: does not match the id pattern (length ${v.length})');
    return v;
  }

  String? optId(String key) => has(key) ? id(key) : null;

  double number(String key) {
    final v = raw[key];
    if (v == null) throw _Reject(ToolDecodeError.missingArgument, '$key: missing');
    if (v is! num) throw _Reject(ToolDecodeError.badType, '$key: expected number, got ${_typeName(v)}');
    final d = v.toDouble();
    if (!d.isFinite) throw _Reject(ToolDecodeError.badValue, '$key: not finite');
    return d;
  }

  double? optNumber(String key) => has(key) ? number(key) : null;

  /// A positive size; the board clamps position and extent later.
  double positive(String key) {
    final v = number(key);
    if (v <= 0) throw _Reject(ToolDecodeError.badValue, '$key: must be > 0, got $v');
    return v;
  }

  double? optPositive(String key) => has(key) ? positive(key) : null;

  BoardColor color() {
    if (!has('color')) return BoardColor.ink;
    final c = BoardColor.fromWire(raw['color']);
    if (c == null) throw _Reject(ToolDecodeError.badValue, 'color: unknown color (${_typeName(raw['color'])})');
    return c;
  }

  BoardColor? optColor() => has('color') ? color() : null;

  double size(double fallback) {
    final v = optNumber('size');
    if (v == null) return fallback;
    return v.clamp(ToolLimits.minTextSize, ToolLimits.maxTextSize).toDouble();
  }

  String? speech() {
    // `accompanying_speech` is what earlier prompts called it.
    final s = optStr('explanation_speech', max: ToolLimits.maxSpeech) ?? optStr('accompanying_speech', max: ToolLimits.maxSpeech);
    return s == null || s.trim().isEmpty ? null : s.trim();
  }

  /// The functions of a plot: `expressions` (items are objects, or bare strings), or the single `expression` that
  /// earlier calls used. Null when neither is given.
  List<PlotSeriesSpec>? series() {
    final v = raw['expressions'];
    if (v == null) {
      final one = optStr('expression', max: ToolLimits.maxExpression);
      return one == null ? null : [PlotSeriesSpec(expression: one)];
    }
    if (v is! List) throw _Reject(ToolDecodeError.badType, 'expressions: expected list, got ${_typeName(v)}');
    if (v.isEmpty || v.length > ToolLimits.maxSeries) {
      throw _Reject(ToolDecodeError.badValue, 'expressions: length ${v.length} not in 1..${ToolLimits.maxSeries}');
    }
    return [
      for (final item in v)
        if (item is String)
          PlotSeriesSpec(expression: _Args({'expression': item}).str('expression', max: ToolLimits.maxExpression))
        else if (item is Map)
          () {
            final i = _Args(item.cast<String, Object?>());
            return PlotSeriesSpec(
              expression: i.str('expression', max: ToolLimits.maxExpression),
              color: i.optColor(),
              label: i.optStr('label', max: ToolLimits.maxLabel),
            );
          }()
        else
          throw _Reject(ToolDecodeError.badType, 'expressions[]: expected object, got ${_typeName(item)}'),
    ];
  }

  List<Edit> edits() {
    final v = raw['edits'];
    if (v == null) throw const _Reject(ToolDecodeError.missingArgument, 'edits: missing');
    if (v is! List) throw _Reject(ToolDecodeError.badType, 'edits: expected list, got ${_typeName(v)}');
    if (v.isEmpty || v.length > ToolLimits.maxEdits) {
      throw _Reject(ToolDecodeError.badValue, 'edits: length ${v.length} not in 1..${ToolLimits.maxEdits}');
    }
    return [
      for (final e in v)
        if (e is Map)
          Edit(
            oldText: _Args(e.cast<String, Object?>()).str('old_text', max: ToolLimits.maxEditText, allowEmpty: true),
            newText: _Args(e.cast<String, Object?>()).str('new_text', max: ToolLimits.maxEditText, allowEmpty: true),
          )
        else
          throw _Reject(ToolDecodeError.badType, 'edits[]: expected object, got ${_typeName(e)}'),
    ];
  }

  DateTime? date(String key) {
    final s = optStr(key, max: 10);
    if (s == null) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (m == null) throw _Reject(ToolDecodeError.badValue, '$key: expected YYYY-MM-DD');
    final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    if (d.month != int.parse(m[2]!) || d.day != int.parse(m[3]!)) {
      throw _Reject(ToolDecodeError.badValue, '$key: not a real date');
    }
    return d;
  }
}

/// Decodes one call into its typed action. Unknown tools and malformed arguments are rejected with a code, never
/// thrown, so one bad call cannot stop the reply (Requirement 24.7).
DecodedCall decodeToolCall(String name, Map<String, Object?> args) {
  final a = _Args(args);
  try {
    final TutorAction action = switch (name) {
      ToolNames.writeText => WriteText(
        elementId: a.id('element_id'),
        at: Pt(a.number('x'), a.number('y')),
        text: _lineBreaks(a.str('text')),
        size: a.size(ToolLimits.defaultTextSize),
        color: a.color(),
        speech: a.speech(),
      ),
      ToolNames.writeMath => WriteMath(
        elementId: a.id('element_id'),
        at: Pt(a.number('x'), a.number('y')),
        latex: a.str('latex', max: ToolLimits.maxLatex),
        size: a.size(ToolLimits.defaultMathSize),
        color: a.color(),
        speech: a.speech(),
      ),
      ToolNames.drawSvg => DrawSvg(
        elementId: a.id('element_id'),
        rect: BRect.fromXYWH(a.number('x'), a.number('y'), a.positive('width'), a.positive('height')),
        svg: a.str('svg', max: ToolLimits.maxSvg),
        speech: a.speech(),
      ),
      ToolNames.plotFunction => _plot(a),
      ToolNames.markLandmarks => _landmarks(a),
      ToolNames.editElement => _edit(a),
      ToolNames.removeElement => RemoveTutorElement(elementId: a.id('element_id')),
      ToolNames.pointAt => _point(a),
      ToolNames.focusViewport => _focus(a),
      ToolNames.updateSessionObservation => UpdateSessionObservation(a.edits()),
      ToolNames.updateMemory => UpdateMemory(a.edits()),
      ToolNames.searchSessionObservations => _search(a),
      ToolNames.resumeExplanation => const ResumeExplanation(),
      _ => throw const _Reject(ToolDecodeError.unknownTool, 'no such tool'),
    };
    return (action: action, error: null, detail: null);
  } on _Reject catch (r) {
    return (action: null, error: r.error, detail: r.detail);
  }
}

PlotFunction _plot(_Args a) {
  final xMin = a.number('x_min'), xMax = a.number('x_max');
  final yMin = a.optNumber('y_min'), yMax = a.optNumber('y_max');
  if (!(xMin < xMax)) throw const _Reject(ToolDecodeError.badValue, 'x_min must be < x_max');
  if ((yMin == null) != (yMax == null) || (yMin != null && !(yMin < yMax!))) {
    throw const _Reject(ToolDecodeError.badValue, 'y_min/y_max must be given together with y_min < y_max');
  }
  final series = a.series();
  if (series == null) throw const _Reject(ToolDecodeError.missingArgument, 'expressions: missing');
  return PlotFunction(
    elementId: a.id('element_id'),
    rect: BRect.fromXYWH(a.number('x'), a.number('y'), a.positive('width'), a.positive('height')),
    expression: series.first.expression,
    xMin: xMin,
    xMax: xMax,
    yMin: yMin,
    yMax: yMax,
    color: series.first.color ?? a.color(),
    label: series.first.label,
    extra: series.skip(1).toList(),
    speech: a.speech(),
  );
}

MarkLandmarks _landmarks(_Args a) {
  final v = a.raw['landmarks'];
  if (v == null) throw const _Reject(ToolDecodeError.missingArgument, 'landmarks: missing');
  if (v is! List || v.any((e) => e is! String)) {
    throw _Reject(ToolDecodeError.badType, 'landmarks: expected list of strings, got ${_typeName(v)}');
  }
  final names = <String>[];
  for (final n in v.cast<String>()) {
    if (!names.contains(n)) names.add(n);
  }
  if (names.isEmpty || names.length > 4) {
    throw _Reject(ToolDecodeError.badValue, 'landmarks: ${names.length} distinct names, expected 1..4');
  }
  final action = MarkLandmarks(targetId: a.id('element_id'), landmarks: names, color: a.color(), speech: a.speech());
  if (action.elementId.length > 200) throw const _Reject(ToolDecodeError.tooLong, 'element_id: longer than 200');
  return action;
}

EditTutorElement _edit(_Args a) {
  final edit = EditTutorElement(
    elementId: a.id('element_id'),
    x: a.optNumber('x'),
    y: a.optNumber('y'),
    width: a.optPositive('width'),
    height: a.optPositive('height'),
    text: a.optStr('text') == null ? null : _lineBreaks(a.optStr('text')!),
    latex: a.optStr('latex', max: ToolLimits.maxLatex),
    svg: a.optStr('svg', max: ToolLimits.maxSvg),
    expressions: a.series(),
    xMin: a.optNumber('x_min'),
    xMax: a.optNumber('x_max'),
    yMin: a.optNumber('y_min'),
    yMax: a.optNumber('y_max'),
    size: a.has('size') ? a.size(ToolLimits.defaultTextSize) : null,
    color: a.optColor(),
    speech: a.speech(),
  );
  if (!edit.changesGeometry && !edit.changesContent) {
    throw const _Reject(ToolDecodeError.missingArgument, 'edit_element: nothing to change');
  }
  return edit;
}

PointAt _point(_Args a) {
  final id = a.optId('element_id');
  final hasPoint = a.has('x') || a.has('y');
  if (id == null && !hasPoint) throw const _Reject(ToolDecodeError.missingArgument, 'point_at: needs element_id or x/y');
  return PointAt(
    at: hasPoint ? Pt(a.number('x'), a.number('y')) : null,
    elementId: id,
    label: a.optStr('label', max: ToolLimits.maxLabel),
    speech: a.speech(),
  );
}

FocusViewport _focus(_Args a) {
  final id = a.optId('element_id');
  final hasRect = a.has('width') || a.has('height');
  final hasPoint = a.has('x') || a.has('y');
  var zoom = a.optNumber('zoom');
  if (zoom != null) zoom = zoom.clamp(ToolLimits.minZoom, ToolLimits.maxZoom).toDouble();
  if (hasRect) {
    return FocusViewport(
      rect: BRect.fromXYWH(a.number('x'), a.number('y'), a.positive('width'), a.positive('height')),
      zoom: zoom,
    );
  }
  if (hasPoint) return FocusViewport(center: Pt(a.number('x'), a.number('y')), zoom: zoom);
  if (id != null) return FocusViewport(elementId: id, zoom: zoom);
  if (zoom != null) return FocusViewport(zoom: zoom);
  throw const _Reject(ToolDecodeError.missingArgument, 'focus_viewport: needs rect, point, element_id or zoom');
}

SearchSessionObservations _search(_Args a) {
  final query = a.optStr('query', max: ToolLimits.maxQuery);
  final from = a.date('from'), to = a.date('to');
  if (query == null && from == null && to == null) {
    throw const _Reject(ToolDecodeError.missingArgument, 'search: needs query, from or to');
  }
  if (from != null && to != null && to.isBefore(from)) throw const _Reject(ToolDecodeError.badValue, 'to is before from');
  return SearchSessionObservations(query: query?.trim(), from: from, to: to);
}
