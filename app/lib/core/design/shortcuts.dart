import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class UndoIntent extends Intent {
  const UndoIntent();
}

class RedoIntent extends Intent {
  const RedoIntent();
}

class ToggleMuteIntent extends Intent {
  const ToggleMuteIntent();
}

class ToggleCaptionsIntent extends Intent {
  const ToggleCaptionsIntent();
}

/// Keyboard shortcuts on web and macOS: undo and redo (Ctrl or Cmd + Z, Shift + Z), mute (M) and captions (C).
/// Screens supply only the handlers they support; shortcuts without a handler are not registered.
class AppShortcutScope extends StatelessWidget {
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onToggleMute;
  final VoidCallback? onToggleCaptions;
  final Widget child;

  const AppShortcutScope({
    super.key,
    required this.child,
    this.onUndo,
    this.onRedo,
    this.onToggleMute,
    this.onToggleCaptions,
  });

  /// Keyboard shortcuts exist on web and on desktop platforms.
  static bool supportsKeyboard(TargetPlatform platform) =>
      kIsWeb || platform == TargetPlatform.macOS || platform == TargetPlatform.windows || platform == TargetPlatform.linux;

  @override
  Widget build(BuildContext context) {
    if (!supportsKeyboard(Theme.of(context).platform)) return child;
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;
    SingleActivator mod(LogicalKeyboardKey key, {bool shift = false}) =>
        SingleActivator(key, meta: isMac, control: !isMac, shift: shift);
    return Shortcuts(
      shortcuts: {
        if (onUndo != null) mod(LogicalKeyboardKey.keyZ): const UndoIntent(),
        if (onRedo != null) mod(LogicalKeyboardKey.keyZ, shift: true): const RedoIntent(),
        if (onToggleMute != null) const SingleActivator(LogicalKeyboardKey.keyM): const ToggleMuteIntent(),
        if (onToggleCaptions != null) const SingleActivator(LogicalKeyboardKey.keyC): const ToggleCaptionsIntent(),
      },
      child: Actions(
        actions: {
          UndoIntent: CallbackAction<UndoIntent>(onInvoke: (_) => onUndo?.call()),
          RedoIntent: CallbackAction<RedoIntent>(onInvoke: (_) => onRedo?.call()),
          ToggleMuteIntent: CallbackAction<ToggleMuteIntent>(onInvoke: (_) => onToggleMute?.call()),
          ToggleCaptionsIntent: CallbackAction<ToggleCaptionsIntent>(onInvoke: (_) => onToggleCaptions?.call()),
        },
        child: FocusTraversalGroup(child: Focus(autofocus: true, child: child)),
      ),
    );
  }
}
