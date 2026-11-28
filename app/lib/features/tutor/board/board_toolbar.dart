// Whiteboard tools: move, pen, line, eraser, undo, redo, clear, colour and size (Requirement 21.2, 21.6, 21.10).
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/floating_panel.dart';
import 'package:dwino_ai/features/tutor/board/board_controller.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/board_color.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// A vertical bar of board tools that floats over the board.
///
/// Every control is a focusable button with a tooltip that doubles as its semantic label, so each works with
/// keyboard and screen readers. Each button listens only to what it shows (the tool, the colour, the size, or the
/// history), so a stroke rebuilds the undo and redo buttons and nothing else.
///
/// On a [compact] layout the bar keeps the primary tools (through redo) and puts the rest behind a "more" button.
/// They open in a short panel beside the bar, so the bar never grows taller.
class BoardToolbar extends StatefulWidget {
  final BoardController controller;
  final bool compact;
  const BoardToolbar({
    super.key,
    required this.controller,
    this.compact = false,
  });

  @override
  State<BoardToolbar> createState() => _BoardToolbarState();
}

class _BoardToolbarState extends State<BoardToolbar> {
  bool _moreOpen = false;

  BoardController get _c => widget.controller;

  Future<void> _confirmClear(BuildContext context) async {
    final t = context.tr;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: BoxConstraints(maxWidth: 560),
        title: DialogTitle(t.board.clearTitle),
        content: Text(t.board.clearMessage),
        actions: [
          TextAction(
            label: t.common.cancel,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          TextAction(
            label: t.board.clearConfirm,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) _c.clear();
  }

  Widget _tool(
    BoardTool tool,
    IconData icon,
    String label, {
    double size = DwinoBoardChrome.icon,
  }) => ValueListenableBuilder<BoardTool>(
    valueListenable: _c.tool,
    builder: (_, current, _) => PanelButton(
      icon: icon,
      tooltip: label,
      iconSize: size,
      selected: current == tool,
      onPressed: () => _c.tool.value = tool,
    ),
  );

  /// Rebuilds [builder] when the history or the read-only state changes.
  Widget _onBoard(Widget Function(BoardState state, bool readOnly) builder) =>
      ValueListenableBuilder2(
        first: _c.state,
        second: _c.readOnly,
        builder: (context, BoardState state, bool readOnly) =>
            builder(state, readOnly),
      );

  List<Widget> _undoRedo(Translations t) => [
    _onBoard(
      (state, readOnly) => PanelButton(
        icon: Symbols.undo,
        tooltip: t.board.undo,
        onPressed: state.canUndo && !readOnly ? _c.undo : null,
      ),
    ),
    _onBoard(
      (state, readOnly) => PanelButton(
        icon: Symbols.redo,
        tooltip: t.board.redo,
        onPressed: state.canRedo && !readOnly ? _c.redo : null,
      ),
    ),
  ];

  Widget _clear(BuildContext context) => _onBoard(
    (state, readOnly) => PanelButton(
      icon: Symbols.delete_sweep,
      tooltip: context.tr.board.clear,
      iconSize: DwinoBoardChrome.iconClear,
      onPressed: state.elements.isNotEmpty && !readOnly
          ? () => _confirmClear(context)
          : null,
    ),
  );

  List<(int, Color, String)> _palette(BuildContext context) {
    final t = context.tr.board;
    final ink = BoardInkPalette.of(context.colors);
    return [
      for (final (c, label) in [
        (BoardColor.ink, t.colorInk),
        (BoardColor.blue, t.colorBlue),
        (BoardColor.red, t.colorRed),
        (BoardColor.green, t.colorGreen),
        (BoardColor.orange, t.colorOrange),
      ])
        (c.code, ink.of(c), label),
    ];
  }

  /// The single pen colour button: a swatch of the current colour that opens the palette.
  Widget _colorButton(BuildContext context) {
    final t = context.tr.board;
    final colors = context.colors;
    final ink = BoardInkPalette.of(colors);
    return ValueListenableBuilder<int>(
      valueListenable: _c.color,
      builder: (context, current, _) => Tooltip(
        message: t.color,
        child: Semantics(
          button: true,
          label: t.color,
          excludeSemantics: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _pickColor(context),
            child: Container(
              width: DwinoBoardChrome.swatch,
              height: DwinoBoardChrome.swatch,
              decoration: BoxDecoration(
                color: resolveBoardColor(current, ink),
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.outline,
                  width: DwinoBoardChrome.swatchBorder,
                ),
              ),
              child: Icon(
                Symbols.palette,
                size: DwinoBoardChrome.swatchIcon,
                color: colors.surfaceRaised,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickColor(BuildContext context) async {
    final colors = context.colors;
    final current = _c.color.value;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: BoxConstraints(maxWidth: 560),
        title: DialogTitle(ctx.tr.board.color),
        content: SizedBox(
          width: DwinoBoardChrome.paletteWidth,
          child: Wrap(
            spacing: DwinoSpacing.md - 2,
            runSpacing: DwinoSpacing.md - 2,
            children: [
              for (final (argb, color, label) in _palette(ctx))
                Tooltip(
                  message: label,
                  child: Semantics(
                    button: true,
                    selected: argb == current,
                    label: label,
                    excludeSemantics: true,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(ctx, argb),
                      child: Container(
                        width: DwinoBoardChrome.paletteSwatch,
                        height: DwinoBoardChrome.paletteSwatch,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: argb == current
                                ? colors.textPrimary
                                : colors.hairline,
                            width: argb == current ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    _c.color.value = picked;
    _c.tool.value = BoardTool.pen;
  }

  /// Pen width, or eraser size while the eraser is selected.
  Widget _sizeSlider(BuildContext context, {required bool horizontal}) {
    final t = context.tr.board;
    final colors = context.colors;
    return ValueListenableBuilder<BoardTool>(
      valueListenable: _c.tool,
      builder: (context, tool, _) {
        final eraser = tool == BoardTool.eraser;
        final notifier = eraser ? _c.eraserRadius : _c.penWidth;
        final min = eraser
            ? BoardTools.minEraserRadius
            : BoardTools.minPenWidth;
        final max = eraser
            ? BoardTools.maxEraserRadius
            : BoardTools.maxPenWidth;
        return ValueListenableBuilder<double>(
          valueListenable: notifier,
          builder: (context, value, _) {
            final slider = SliderTheme(
              data: SliderTheme.of(context).copyWith(
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: DwinoBoardChrome.sliderThumbRadius,
                ),
              ),
              child: Slider(
                value: value.clamp(min, max).toDouble(),
                min: min,
                max: max,
                divisions: (max - min).round(),
                label: value.round().toString(),
                onChanged: (v) => notifier.value = v,
                padding: EdgeInsets.zero,
              ),
            );
            final label = Text(
              value.round().toString(),
              style: TextStyle(
                fontSize: DwinoBoardChrome.sizeLabel,
                color: colors.textSecondary,
              ),
            );
            final sized = Tooltip(
              message: eraser ? t.eraserWidth : t.penWidth,
              child: SizedBox(
                width: horizontal
                    ? DwinoBoardChrome.sliderLengthHorizontal
                    : DwinoBoardChrome.sliderThickness,
                height: horizontal
                    ? DwinoBoardChrome.sliderThickness
                    : DwinoBoardChrome.sliderLength,
                child: horizontal
                    ? slider
                    : RotatedBox(quarterTurns: 1, child: slider),
              ),
            );
            return horizontal
                ? Row(mainAxisSize: MainAxisSize.min, children: [sized, label])
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [sized, label],
                  );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final compact = widget.compact;
    final primary = [
      _tool(
        BoardTool.pan,
        Symbols.pan_tool,
        t.board.toolPan,
        size: DwinoBoardChrome.iconSmall,
      ),
      _tool(
        BoardTool.pen,
        Symbols.edit,
        t.board.toolPen,
        size: DwinoBoardChrome.iconPen,
      ),
      _tool(BoardTool.line, Symbols.diagonal_line, t.board.toolLine),
      _tool(
        BoardTool.eraser,
        Symbols.ink_eraser,
        t.board.toolEraser,
        size: DwinoBoardChrome.iconSmall,
      ),
      ..._undoRedo(t),
    ];
    final bar = FloatingPanel(
      child: Semantics(
        container: true,
        label: t.board.toolbar,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: DwinoBoardChrome.gap,
          children: [
            ...primary,
            if (!compact) ...[
              _clear(context),
              const SizedBox(height: DwinoBoardChrome.groupGap),
              _colorButton(context),
              const SizedBox(height: DwinoBoardChrome.groupGap),
              _sizeSlider(context, horizontal: false),
            ] else
              PanelButton(
                icon: Symbols.more_horiz,
                tooltip: t.board.moreTools,
                selected: _moreOpen,
                onPressed: () => setState(() => _moreOpen = !_moreOpen),
              ),
          ],
        ),
      ),
    );
    if (!compact || !_moreOpen) return bar;
    final panel = FloatingPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: DwinoBoardChrome.groupGap,
        vertical: DwinoBoardChrome.barPadding,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: DwinoBoardChrome.barPadding,
        children: [
          _clear(context),
          _colorButton(context),
          _sizeSlider(context, horizontal: true),
        ],
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        bar,
        const SizedBox(width: DwinoSpacing.sm),
        panel,
      ],
    );
  }
}

/// Rebuilds when either of two listenables changes.
class ValueListenableBuilder2<A, B> extends StatelessWidget {
  final ValueListenable<A> first;
  final ValueListenable<B> second;
  final Widget Function(BuildContext context, A a, B b) builder;
  const ValueListenableBuilder2({
    super.key,
    required this.first,
    required this.second,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<A>(
    valueListenable: first,
    builder: (context, a, _) => ValueListenableBuilder<B>(
      valueListenable: second,
      builder: (context, b, _) => builder(context, a, b),
    ),
  );
}
