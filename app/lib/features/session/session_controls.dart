// The control cluster of the session screen: upload, mute, captions and full screen (Requirements 21.10, 29.6). Every control is a focusable button with a tooltip that is also its semantic label.
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/floating_panel.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

class SessionControlCluster extends StatelessWidget {
  final bool muted;
  final bool captionsOn;

  final int uploadCount;

  final VoidCallback onToggleMute;
  final VoidCallback onToggleCaptions;
  final VoidCallback onUpload;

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
    required this.onToggleMute,
    required this.onToggleCaptions,
    required this.onUpload,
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
        ],
      ),
    );
  }
}
