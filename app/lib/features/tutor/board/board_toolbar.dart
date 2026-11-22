// Whiteboard tools: pen, line, eraser, move, colour, undo, redo and clear (Requirement 21.2, 21.6, 21.10).
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Every control is a focusable button with a tooltip that doubles as its semantic label, so each works with
/// keyboard and screen readers. Only the undo, redo and clear buttons listen to the board.
class BoardToolbar extends StatelessWidget {
  final BoardController controller;
  const BoardToolbar({super.key, required this.controller});

  Future<void> _confirmClear(BuildContext context) async {
    final t = context.tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.board.clearTitle),
        content: Text(t.board.clearMessage),
        actions: [
          TextAction(label: t.common.cancel, onPressed: () => Navigator.pop(ctx, false)),
          TextAction(label: t.board.clearConfirm, onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (confirmed == true) controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.board;
    final colors = context.colors;
    Widget toolButton(BoardTool tool, IconData icon, String label) => ValueListenableBuilder<BoardTool>(
      valueListenable: controller.tool,
      builder: (_, current, _) => IconAction(
        icon: icon,
        tooltip: label,
        selected: current == tool,
        onPressed: () => controller.tool.value = tool,
      ),
    );

    final ink = BoardInkPalette.of(colors);
    final palette = <(int, Color, String)>[
      for (final (c, label) in [
        (BoardColor.ink, t.colorInk),
        (BoardColor.blue, t.colorBlue),
        (BoardColor.red, t.colorRed),
        (BoardColor.green, t.colorGreen),
        (BoardColor.orange, t.colorOrange),
      ])
        (c.code, ink.of(c), label),
    ];

    return Semantics(
      container: true,
      label: t.toolbar,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          toolButton(BoardTool.pen, Symbols.edit, t.toolPen),
          toolButton(BoardTool.line, Symbols.horizontal_rule, t.toolLine),
          toolButton(BoardTool.eraser, Symbols.ink_eraser, t.toolEraser),
          toolButton(BoardTool.pan, Symbols.pan_tool, t.toolPan),
          ValueListenableBuilder<int>(
            valueListenable: controller.color,
            builder: (context, current, _) => PopupMenuButton<int>(
              tooltip: t.color,
              onSelected: (argb) => controller.color.value = argb,
              icon: Container(
                width: DwinoSpacing.xl,
                height: DwinoSpacing.xl,
                decoration: BoxDecoration(
                  color: resolveBoardColor(current, ink),
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.outline),
                ),
              ),
              itemBuilder: (_) => [
                for (final (argb, color, label) in palette)
                  CheckedPopupMenuItem<int>(
                    value: argb,
                    checked: argb == current,
                    child: Row(
                      children: [
                        Container(
                          width: DwinoSpacing.lg,
                          height: DwinoSpacing.lg,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: DwinoSpacing.md),
                        Flexible(child: Text(label)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          ValueListenableBuilder2(
            first: controller.state,
            second: controller.readOnly,
            builder: (context, BoardState state, bool readOnly) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconAction(
                  icon: Symbols.undo,
                  tooltip: t.undo,
                  onPressed: state.canUndo && !readOnly ? controller.undo : null,
                ),
                IconAction(
                  icon: Symbols.redo,
                  tooltip: t.redo,
                  onPressed: state.canRedo && !readOnly ? controller.redo : null,
                ),
                IconAction(
                  icon: Symbols.delete_sweep,
                  tooltip: t.clear,
                  onPressed: state.elements.isNotEmpty && !readOnly ? () => _confirmClear(context) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rebuilds when either of two listenables changes.
class ValueListenableBuilder2<A, B> extends StatelessWidget {
  final ValueListenable<A> first;
  final ValueListenable<B> second;
  final Widget Function(BuildContext context, A a, B b) builder;
  const ValueListenableBuilder2({super.key, required this.first, required this.second, required this.builder});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<A>(
    valueListenable: first,
    builder: (context, a, _) => ValueListenableBuilder<B>(
      valueListenable: second,
      builder: (context, b, _) => builder(context, a, b),
    ),
  );
}
