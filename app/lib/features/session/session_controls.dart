// The control cluster of the session screen: mute, captions, upload, full screen and an overflow menu (Requirements
// 21.10, 29.6). Every control is a focusable button with a tooltip that is also its semantic label.
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/floating_panel.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

enum SessionMenuAction { undo, redo, memory, end }

class SessionControlCluster extends StatelessWidget {
  final bool muted;
  final bool captionsOn;

  final int uploadCount;
  final bool canUndo;
  final bool canRedo;

  /// The Student_Memory belongs to the Personal_Workspace only.
  final bool showMemory;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleCaptions;
  final VoidCallback onUpload;
  final ValueChanged<SessionMenuAction> onMenu;

  /// Hides the top bar so the board gets the whole screen. No button when null.
  final VoidCallback? onToggleFullscreen;
  final bool fullscreen;

  /// [Axis.vertical] for a bar floating at the side of the board.
  final Axis axis;

  const SessionControlCluster({
    super.key,
    required this.muted,
    required this.captionsOn,
    required this.uploadCount,
    required this.canUndo,
    required this.canRedo,
    required this.showMemory,
    required this.onToggleMute,
    required this.onToggleCaptions,
    required this.onUpload,
    required this.onMenu,
    this.axis = Axis.horizontal,
    this.onToggleFullscreen,
    this.fullscreen = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.session;
    final c = context.colors;
    return Semantics(
      container: true,
      child: Flex(
        direction: axis,
        mainAxisSize: MainAxisSize.min,
        spacing: DwinoBoardChrome.gap,
        children: [
          Badge(
            isLabelVisible: uploadCount > 0,
            label: Text('$uploadCount'),
            // Inside the button, so the rounded panel does not clip it.
            offset: const Offset(-DwinoSpacing.xs, DwinoSpacing.xs),
            child: PanelButton(icon: Symbols.attach_file, tooltip: t.upload, onPressed: onUpload),
          ),
          PanelButton(
            icon: muted ? Symbols.mic_off : Symbols.mic,
            tooltip: muted ? t.unmute : t.mute,
            color: muted ? c.danger : null,
            onPressed: onToggleMute,
          ),
          PanelButton(
            icon: captionsOn ? Symbols.closed_caption : Symbols.closed_caption_off,
            tooltip: captionsOn ? t.captionsOff : t.captionsOn,
            onPressed: onToggleCaptions,
          ),
          if (onToggleFullscreen != null)
            PanelButton(
              icon: fullscreen ? Symbols.fullscreen_exit : Symbols.fullscreen,
              tooltip: fullscreen ? t.exitFullscreen : t.fullscreen,
              iconSize: DwinoBoardChrome.iconFullscreen,
              onPressed: onToggleFullscreen,
            ),
          PopupMenuButton<SessionMenuAction>(
            tooltip: t.more,
            iconSize: DwinoBoardChrome.icon,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              minimumSize: WidgetStatePropertyAll(Size.square(DwinoBoardChrome.buttonSize)),
            ),
            icon: const Icon(Symbols.more_vert),
            onSelected: onMenu,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: SessionMenuAction.undo,
                enabled: canUndo,
                child: _item(Symbols.undo, context.tr.board.undo),
              ),
              PopupMenuItem(
                value: SessionMenuAction.redo,
                enabled: canRedo,
                child: _item(Symbols.redo, context.tr.board.redo),
              ),
              if (showMemory)
                PopupMenuItem(value: SessionMenuAction.memory, child: _item(Symbols.psychology, t.memory)),
              PopupMenuItem(value: SessionMenuAction.end, child: _item(Symbols.logout, t.endSession)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(IconData icon, String label) => Row(
    children: [
      Icon(icon),
      const SizedBox(width: DwinoSpacing.md),
      Flexible(child: Text(label)),
    ],
  );
}
