// Serialisable board operations. They are the payload of `board_ops` events, so autosave, resume and Replay share
// one code path (Requirement 20, 21). Pure Dart.
import 'package:dwino_ai/features/tutor/board/model/board_state.dart' show RegistryEntry;
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';

sealed class BoardOp {
  const BoardOp();

  Map<String, Object?> toJson();

  /// Decodes a stored op, or null when the map is malformed or of an unknown kind.
  static BoardOp? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      switch (json['op']) {
        case 'add_stroke':
          final e = BoardElement.fromJson(json['e']);
          return e is InkStroke ? AddStroke(e) : null;
        case 'replace_strokes':
          final added = <InkStroke>[];
          for (final a in json['add'] as List) {
            final e = BoardElement.fromJson(a);
            if (e is! InkStroke) return null;
            added.add(e);
          }
          return ReplaceStrokes(removedIds: [for (final i in json['rm'] as List) i as String], added: added);
        case 'add_element':
          final e = BoardElement.fromJson(json['e']);
          return e == null ? null : AddElement(e, turn: json['turn'] as int? ?? 0);
        case 'edit_element':
          final r = json['r'];
          BRect? rect;
          if (r is List) {
            rect = BRect.fromLTRB(
              (r[0] as num).toDouble(),
              (r[1] as num).toDouble(),
              (r[2] as num).toDouble(),
              (r[3] as num).toDouble(),
            );
          }
          final replacement = json['e'] == null ? null : BoardElement.fromJson(json['e']);
          if (json['e'] != null && replacement == null) return null;
          return EditElement(json['id'] as String, rect: rect, replacement: replacement);
        case 'remove_element':
          return RemoveElement(json['id'] as String);
        case 'delta':
          final added = <(int, BoardElement)>[];
          for (final a in json['add'] as List) {
            final e = BoardElement.fromJson((a as Map)['e']);
            if (e == null) return null;
            added.add((a['i'] as int, e));
          }
          final registry = <String, RegistryEntry>{};
          for (final kv in (json['reg'] as Map).entries) {
            final entry = RegistryEntry.fromJson(kv.value);
            if (entry == null) return null;
            registry[kv.key as String] = entry;
          }
          return ApplyDelta(removedIds: [for (final i in json['rm'] as List) i as String], added: added, registry: registry);
        case 'clear':
          return const Clear();
        case 'undo':
          return const Undo();
        case 'redo':
          return const Redo();
      }
    } on Object {
      return null;
    }
    return null;
  }
}

/// A finished Student stroke.
final class AddStroke extends BoardOp {
  final InkStroke stroke;
  const AddStroke(this.stroke);

  @override
  Map<String, Object?> toJson() => {'op': 'add_stroke', 'e': stroke.toJson()};
}

/// The eraser: removes elements by id and adds the remaining runs of erased strokes.
final class ReplaceStrokes extends BoardOp {
  final List<String> removedIds;
  final List<InkStroke> added;
  const ReplaceStrokes({required this.removedIds, required this.added});

  @override
  Map<String, Object?> toJson() => {
    'op': 'replace_strokes',
    'rm': removedIds,
    'add': [for (final s in added) s.toJson()],
  };
}

/// A Tutor element. Registered in the Tutor registry; [turn] is the Student turn index that caused it.
final class AddElement extends BoardOp {
  final BoardElement element;
  final int turn;
  const AddElement(this.element, {this.turn = 0});

  @override
  Map<String, Object?> toJson() => {'op': 'add_element', 'e': element.toJson(), 'turn': turn};
}

/// In-place edit of a Tutor element: a new rectangle, replacement content of the same type, or both.
final class EditElement extends BoardOp {
  final String id;
  final BRect? rect;
  final BoardElement? replacement;
  const EditElement(this.id, {this.rect, this.replacement});

  @override
  Map<String, Object?> toJson() => {
    'op': 'edit_element',
    'id': id,
    if (rect != null) 'r': [rect!.left, rect!.top, rect!.right, rect!.bottom],
    if (replacement != null) 'e': replacement!.toJson(),
  };
}

final class RemoveElement extends BoardOp {
  final String id;
  const RemoveElement(this.id);

  @override
  Map<String, Object?> toJson() => {'op': 'remove_element', 'id': id};
}

final class Clear extends BoardOp {
  const Clear();

  @override
  Map<String, Object?> toJson() => {'op': 'clear'};
}

final class Undo extends BoardOp {
  const Undo();

  @override
  Map<String, Object?> toJson() => {'op': 'undo'};
}

final class Redo extends BoardOp {
  const Redo();

  @override
  Map<String, Object?> toJson() => {'op': 'redo'};
}

/// The net effect of an undo or redo, stored in place of the command. Undo history is not persisted, so a
/// command could not be replayed after a checkpoint; a delta applies to any state without history.
final class ApplyDelta extends BoardOp {
  final List<String> removedIds;

  /// Elements to insert with their index in the resulting z-order, ascending.
  final List<(int, BoardElement)> added;

  /// Registry entries of the added Tutor elements.
  final Map<String, RegistryEntry> registry;

  const ApplyDelta({required this.removedIds, required this.added, required this.registry});

  bool get isEmpty => removedIds.isEmpty && added.isEmpty;

  @override
  Map<String, Object?> toJson() => {
    'op': 'delta',
    'rm': removedIds,
    'add': [
      for (final (i, e) in added) {'i': i, 'e': e.toJson()},
    ],
    'reg': {for (final kv in registry.entries) kv.key: kv.value.toJson()},
  };
}
