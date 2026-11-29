// Board state and the single place where operations are applied (Requirement 21, 24). Pure Dart.
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/board/plot/expression.dart';

/// Why an op changed nothing. Logged by the caller as a code, never with content.
enum SkipReason {
  duplicateId,
  unknownId,
  notTutorElement,
  invalid,
  nothingToUndo,
  nothingToRedo,
  nothingChanged,
}

/// What the Tutor registry knows about one element it created.
final class RegistryEntry {
  final ElementType type;
  final BRect rect;
  final int turn;
  const RegistryEntry({required this.type, required this.rect, required this.turn});

  RegistryEntry withRect(BRect r) => RegistryEntry(type: type, rect: r, turn: turn);

  @override
  bool operator ==(Object other) => other is RegistryEntry && other.type == type && other.rect == rect && other.turn == turn;

  @override
  int get hashCode => Object.hash(type, rect, turn);

  Map<String, Object?> toJson() => {
    'type': type.name,
    'r': [rect.left, rect.top, rect.right, rect.bottom],
    'turn': turn,
  };

  static RegistryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      final type = ElementType.values.firstWhere((t) => t.name == json['type']);
      final r = json['r'] as List;
      return RegistryEntry(
        type: type,
        rect: BRect.fromLTRB(
          (r[0] as num).toDouble(),
          (r[1] as num).toDouble(),
          (r[2] as num).toDouble(),
          (r[3] as num).toDouble(),
        ),
        turn: json['turn'] as int,
      );
    } on Object {
      return null;
    }
  }
}

/// The result of [BoardState.tryApply]: the new state and, when nothing changed, why.
final class ApplyResult {
  final BoardState state;
  final SkipReason? skipped;
  const ApplyResult(this.state, [this.skipped]);
}

/// One Student history step: what it added and what it removed (with positions), so it can be undone and redone
/// without touching Tutor changes made in between.
final class _HistoryEntry {
  final List<BoardElement> added;
  final List<(int, BoardElement)> removed;
  final Map<String, RegistryEntry> removedRegistry;
  const _HistoryEntry(this.added, this.removed, this.removedRegistry);
}

/// Immutable board state. Elements are in z-order. Student ink is never in [registry], so no Tutor call can
/// address it.
final class BoardState {
  static const int maxHistory = 200;

  final List<BoardElement> elements;
  final Map<String, RegistryEntry> registry;
  final int revision;
  final List<_HistoryEntry> _undo;
  final List<_HistoryEntry> _redo;

  const BoardState._(this.elements, this.registry, this.revision, this._undo, this._redo);

  const BoardState.empty() : this._(const [], const {}, 0, const [], const []);

  /// Restores a state from a stored snapshot. History is not persisted.
  BoardState.restored({required List<BoardElement> elements, required Map<String, RegistryEntry> registry, required int revision})
    : this._(List.unmodifiable(elements), Map.unmodifiable(registry), revision, const [], const []);

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  int get undoDepth => _undo.length;

  BoardElement? elementById(String id) {
    for (final e in elements) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Element ids of an element list, built once per list (lists are immutable), so id checks in a loop stay cheap.
  static final Expando<Set<String>> _ids = Expando<Set<String>>();

  bool _has(String id) => (_ids[elements] ??= {for (final e in elements) e.id}).contains(id);

  /// Applies [op]. An op that cannot apply returns this state unchanged.
  BoardState apply(BoardOp op) => tryApply(op).state;

  ApplyResult tryApply(BoardOp op) => switch (op) {
    AddStroke() => _addStroke(op),
    ReplaceStrokes() => _replace(op),
    AddElement() => _addElement(op),
    EditElement() => _edit(op),
    RemoveElement() => _remove(op),
    Clear() => _clear(),
    Undo() => _undoStep(),
    Redo() => _redoStep(),
    ApplyDelta() => _delta(op),
  };

  ApplyResult _skip(SkipReason r) => ApplyResult(this, r);

  BoardState _next(
    List<BoardElement> elements,
    Map<String, RegistryEntry> registry, {
    List<_HistoryEntry>? undo,
    List<_HistoryEntry>? redo,
  }) => BoardState._(
    List.unmodifiable(elements),
    Map.unmodifiable(registry),
    revision + 1,
    undo ?? _undo,
    redo ?? _redo,
  );

  List<_HistoryEntry> _pushed(_HistoryEntry e) {
    final list = [..._undo, e];
    return list.length > maxHistory ? list.sublist(list.length - maxHistory) : list;
  }

  /// Clamps every point; null when a point is not finite.
  static InkStroke? _cleanStroke(InkStroke s, {required int minPoints}) {
    if (s.points.length < minPoints || !s.width.isFinite || s.width <= 0) return null;
    final points = <Pt>[];
    for (final p in s.points) {
      final c = BoardGeometry.clampPoint(p);
      if (c == null) return null;
      points.add(c);
    }
    return s.copyWith(points: points);
  }

  ApplyResult _addStroke(AddStroke op) {
    if (op.stroke.origin != Origin.student) return _skip(SkipReason.invalid);
    final stroke = _cleanStroke(op.stroke, minPoints: 1);
    if (stroke == null) return _skip(SkipReason.invalid);
    if (_has(stroke.id)) return _skip(SkipReason.duplicateId);
    return ApplyResult(
      _next([...elements, stroke], registry, undo: _pushed(_HistoryEntry([stroke], const [], const {})), redo: const []),
    );
  }

  /// Ids of landmark elements that point at any of [ids].
  Set<String> _dependents(Set<String> ids) => {
    for (final e in elements)
      if (e is LandmarkElement && ids.contains(e.targetId)) e.id,
  };

  ApplyResult _replace(ReplaceStrokes op) {
    final added = <InkStroke>[];
    final seen = <String>{};
    for (final s in op.added) {
      final c = _cleanStroke(s, minPoints: 2);
      if (c == null) return _skip(SkipReason.invalid);
      if (!seen.add(c.id)) return _skip(SkipReason.duplicateId);
      added.add(c);
    }
    final ids = {for (final id in op.removedIds) if (_has(id)) id};
    for (final a in added) {
      // A new id may reuse an id that this same op removes, but never one that stays.
      if (_has(a.id) && !ids.contains(a.id)) return _skip(SkipReason.duplicateId);
    }
    if (ids.isEmpty && added.isEmpty) return _skip(SkipReason.nothingChanged);
    final removeAll = {...ids, ..._dependents(ids)};
    final removed = <(int, BoardElement)>[];
    final kept = <BoardElement>[];
    for (var i = 0; i < elements.length; i++) {
      if (removeAll.contains(elements[i].id)) {
        removed.add((i, elements[i]));
      } else {
        kept.add(elements[i]);
      }
    }
    final reg = {...registry};
    final removedReg = <String, RegistryEntry>{};
    for (final id in removeAll) {
      final entry = reg.remove(id);
      if (entry != null) removedReg[id] = entry;
    }
    return ApplyResult(
      _next(
        [...kept, ...added],
        reg,
        undo: _pushed(_HistoryEntry(added, removed, removedReg)),
        redo: const [],
      ),
    );
  }

  /// Cleans a Tutor element: clamps coordinates, checks finiteness and landmark targets.
  BoardElement? _cleanTutorElement(BoardElement e) {
    switch (e) {
      case InkStroke():
        return _cleanStroke(e, minPoints: 2);
      case LandmarkElement():
        final target = registry[e.targetId];
        if (target == null) return null;
        final markers = <Marker>[];
        for (final m in e.markers) {
          final c = BoardGeometry.clampPoint(m.at);
          if (c == null) return null;
          markers.add(Marker(c, m.label));
        }
        return LandmarkElement(
          id: e.id,
          origin: e.origin,
          targetId: e.targetId,
          name: e.name,
          markers: markers,
          argb: e.argb,
        );
      default:
        final rect = BoardGeometry.clampRect(e.bounds);
        if (rect == null) return null;
        if (e is PlotElement && e.series.any((s) => PlotExpression.parse(s.expression) == null)) return null;
        if (e is PlotElement && !(e.xMin.isFinite && e.xMax.isFinite && e.xMin < e.xMax)) return null;
        if (e is PlotElement && (!(e.yMin?.isFinite ?? true) || !(e.yMax?.isFinite ?? true))) return null;
        if (e is TextElement && !e.size.isFinite) return null;
        if (e is MathElement && !e.size.isFinite) return null;
        return e.withRect(rect);
    }
  }

  ApplyResult _addElement(AddElement op) {
    final e = op.element;
    if (e.origin != Origin.tutor) return _skip(SkipReason.notTutorElement);
    if (_has(e.id) || registry.containsKey(e.id)) return _skip(SkipReason.duplicateId);
    final clean = _cleanTutorElement(e);
    if (clean == null) return _skip(SkipReason.invalid);
    final reg = {
      ...registry,
      clean.id: RegistryEntry(type: clean.type, rect: clean.bounds, turn: op.turn),
    };
    return ApplyResult(_next([...elements, clean], reg));
  }

  ApplyResult _edit(EditElement op) {
    final entry = registry[op.id];
    if (entry == null) return _skip(SkipReason.unknownId);
    final index = elements.indexWhere((e) => e.id == op.id);
    if (index < 0) return _skip(SkipReason.unknownId);
    var current = elements[index];
    if (op.rect == null && op.replacement == null) return _skip(SkipReason.invalid);
    final replacement = op.replacement;
    if (replacement != null) {
      if (replacement.id != op.id || replacement.type != current.type || replacement.origin != Origin.tutor) {
        return _skip(SkipReason.invalid);
      }
      if (replacement is LandmarkElement && replacement.targetId != (current as LandmarkElement).targetId) {
        return _skip(SkipReason.invalid);
      }
      current = replacement;
    }
    if (op.rect != null) {
      if (!current.hasRect) return _skip(SkipReason.invalid);
      current = current.withRect(op.rect!);
    }
    final clean = _cleanTutorElement(current);
    if (clean == null) return _skip(SkipReason.invalid);
    if (clean == elements[index]) return _skip(SkipReason.nothingChanged);
    final next = [...elements]..[index] = clean;
    final reg = {...registry, op.id: entry.withRect(clean.bounds)};
    return ApplyResult(_next(next, reg));
  }

  ApplyResult _remove(RemoveElement op) {
    if (!registry.containsKey(op.id)) return _skip(SkipReason.unknownId);
    final gone = {op.id, ..._dependents({op.id})};
    final reg = {...registry}..removeWhere((id, _) => gone.contains(id));
    return ApplyResult(_next([for (final e in elements) if (!gone.contains(e.id)) e], reg));
  }

  ApplyResult _clear() {
    if (elements.isEmpty) return _skip(SkipReason.nothingChanged);
    final entry = _HistoryEntry(const [], [for (var i = 0; i < elements.length; i++) (i, elements[i])], {...registry});
    return ApplyResult(_next(const [], const {}, undo: _pushed(entry), redo: const []));
  }

  ApplyResult _undoStep() {
    if (_undo.isEmpty) return _skip(SkipReason.nothingToUndo);
    final entry = _undo.last;
    final addedIds = {for (final a in entry.added) a.id};
    final list = [for (final e in elements) if (!addedIds.contains(e.id)) e];
    for (final (index, element) in entry.removed) {
      if (_has(element.id) && !addedIds.contains(element.id)) continue;
      list.insert(index.clamp(0, list.length), element);
    }
    final reg = {...registry}..removeWhere((id, _) => addedIds.contains(id));
    for (final kv in entry.removedRegistry.entries) {
      if (list.any((e) => e.id == kv.key)) reg[kv.key] = kv.value;
    }
    return ApplyResult(
      _next(list, reg, undo: _undo.sublist(0, _undo.length - 1), redo: [..._redo, entry]),
    );
  }

  ApplyResult _redoStep() {
    if (_redo.isEmpty) return _skip(SkipReason.nothingToRedo);
    final entry = _redo.last;
    final removedIds = {for (final (_, e) in entry.removed) e.id};
    final list = [
      for (final e in elements)
        if (!removedIds.contains(e.id)) e,
    ];
    for (final a in entry.added) {
      if (!list.any((e) => e.id == a.id)) list.add(a);
    }
    final reg = {...registry}..removeWhere((id, _) => removedIds.contains(id));
    return ApplyResult(
      _next(list, reg, undo: _pushed(entry), redo: _redo.sublist(0, _redo.length - 1)),
    );
  }

  ApplyResult _delta(ApplyDelta op) {
    if (op.isEmpty) return _skip(SkipReason.nothingChanged);
    final gone = op.removedIds.toSet();
    final list = [for (final e in elements) if (!gone.contains(e.id)) e];
    final incoming = {for (final (_, e) in op.added) e.id};
    list.removeWhere((e) => incoming.contains(e.id));
    for (final (index, element) in op.added) {
      list.insert(index.clamp(0, list.length), element);
    }
    final reg = {...registry}..removeWhere((id, _) => gone.contains(id));
    reg.addAll(op.registry);
    return ApplyResult(_next(list, reg));
  }

  /// The delta that turns this state into [after]: elements that vanished and elements that appeared.
  ApplyDelta deltaTo(BoardState after) {
    final before = {for (final e in elements) e.id};
    final now = {for (final e in after.elements) e.id};
    final added = <(int, BoardElement)>[];
    for (var i = 0; i < after.elements.length; i++) {
      if (!before.contains(after.elements[i].id)) added.add((i, after.elements[i]));
    }
    return ApplyDelta(
      removedIds: [for (final id in before) if (!now.contains(id)) id],
      added: added,
      registry: {
        for (final (_, e) in added)
          if (after.registry[e.id] != null) e.id: after.registry[e.id]!,
      },
    );
  }

  /// Snapshot of elements and registry (viewport and checkpoint encoding are added by the journal).
  Map<String, Object?> toJson() => {
    'v': 1,
    'revision': revision,
    'elements': [for (final e in elements) e.toJson()],
    'registry': {for (final kv in registry.entries) kv.key: kv.value.toJson()},
  };

  static BoardState? fromJson(Object? json) {
    if (json is! Map || json['v'] != 1) return null;
    try {
      final elements = <BoardElement>[];
      for (final e in json['elements'] as List) {
        final element = BoardElement.fromJson(e);
        if (element == null) return null;
        elements.add(element);
      }
      final registry = <String, RegistryEntry>{};
      for (final kv in (json['registry'] as Map).entries) {
        final entry = RegistryEntry.fromJson(kv.value);
        if (entry == null) return null;
        registry[kv.key as String] = entry;
      }
      return BoardState.restored(elements: elements, registry: registry, revision: json['revision'] as int);
    } on Object {
      return null;
    }
  }
}
