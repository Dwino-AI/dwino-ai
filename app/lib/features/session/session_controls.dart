// The control cluster of the session screen: mute, captions, upload, stop and an overflow menu (Requirements 21.10,
// 29.6). Every control is a focusable button with a tooltip that is also its semantic label.
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

enum SessionMenuAction { undo, redo, memory, end }

class SessionControlCluster extends StatelessWidget {
  final bool muted;
  final bool captionsOn;

  /// The Tutor is speaking or drawing: the stop control shows.
  final bool speaking;
  final int uploadCount;
  final bool canUndo;
  final bool canRedo;

  /// The Student_Memory belongs to the Personal_Workspace only.
  final bool showMemory;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleCaptions;
  final VoidCallback onUpload;
  final VoidCallback onStop;
  final ValueChanged<SessionMenuAction> onMenu;

  const SessionControlCluster({
    super.key,
    required this.muted,
    required this.captionsOn,
    required this.speaking,
    required this.uploadCount,
    required this.canUndo,
    required this.canRedo,
    required this.showMemory,
    required this.onToggleMute,
    required this.onToggleCaptions,
    required this.onUpload,
    required this.onStop,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.session;
    return Semantics(
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (speaking) IconAction(icon: Symbols.stop_circle, tooltip: t.stop, onPressed: onStop),
          IconAction(
            icon: muted ? Symbols.mic_off : Symbols.mic,
            tooltip: muted ? t.unmute : t.mute,
            selected: muted,
            onPressed: onToggleMute,
          ),
          IconAction(
            icon: captionsOn ? Symbols.closed_caption : Symbols.closed_caption_disabled,
            tooltip: captionsOn ? t.captionsOff : t.captionsOn,
            selected: captionsOn,
            onPressed: onToggleCaptions,
          ),
          Badge(
            isLabelVisible: uploadCount > 0,
            label: Text('$uploadCount'),
            child: IconAction(icon: Symbols.attach_file, tooltip: t.upload, onPressed: onUpload),
          ),
          PopupMenuButton<SessionMenuAction>(
            tooltip: t.more,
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
