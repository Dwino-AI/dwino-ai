import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/features/tutor/playback/playback_engine.dart' show TutorActivity;
import 'package:dwino_ai/features/tutor/voice/microphone_controller.dart';
import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

enum TurnIndicator { listening, capturing, sending, thinking, optimizing, muted, preparing, unavailable }

/// What the status pill shows. A muted microphone wins over everything except a turn that is already in flight,
/// because the Student must still see that the Tutor is working on the last turn.
///
/// [preparing] is true while voice is being set up before the microphone opens (voice checks, model loading).
TurnIndicator turnIndicatorOf(TurnState turn, {required bool muted, required MicState mic, bool preparing = false}) {
  switch (turn) {
    case TurnState.sending:
    case TurnState.finalizing:
      return TurnIndicator.sending;
    case TurnState.thinking:
      return TurnIndicator.thinking;
    case TurnState.capturing:
    case TurnState.judging:
      return TurnIndicator.capturing;
    case TurnState.idle:
      if (muted) return TurnIndicator.muted;
      // Unmuted but not listening: the microphone is starting, or voice cannot run (no permission, no device, voice
      // models missing or failing). A banner says why; the pill must not claim the Student turned it off.
      return switch (mic) {
        MicState.listening => TurnIndicator.listening,
        MicState.starting => TurnIndicator.preparing,
        MicState.permissionDenied || MicState.failed => TurnIndicator.unavailable,
        MicState.idle || MicState.closed => preparing ? TurnIndicator.preparing : TurnIndicator.unavailable,
      };
  }
}

/// Small pill that tells the turn state without covering the board (Requirement 22.10). Screen readers hear every
/// change (Requirement 39.9).
class TurnStatusIndicator extends StatelessWidget {
  final TurnIndicator indicator;

  /// The heading of the Tutor's latest thought, shown with the thinking state.
  final String? thought;

  /// What the Tutor is doing on the board or out loud. When set it is shown instead of [indicator].
  final TutorActivity? activity;
  const TurnStatusIndicator({super.key, required this.indicator, this.thought, this.activity});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.turn;
    final c = context.colors;
    final (icon, label, color) = switch (activity) {
      TutorActivity.speaking => (Icons.volume_up_outlined, t.speaking, c.brandText),
      TutorActivity.writingText => (Icons.edit_outlined, t.writingText, c.brandText),
      TutorActivity.writingMath => (Icons.functions, t.writingMath, c.brandText),
      TutorActivity.plotting => (Icons.show_chart, t.plotting, c.brandText),
      TutorActivity.drawing => (Icons.draw_outlined, t.drawing, c.brandText),
      TutorActivity.editing => (Icons.auto_fix_normal, t.editing, c.brandText),
      TutorActivity.pointing => (Icons.ads_click, t.pointing, c.brandText),
      null => switch (indicator) {
      TurnIndicator.listening => (Icons.mic_none, t.listening, c.successText),
      TurnIndicator.capturing => (Icons.graphic_eq, t.capturing, c.brandText),
      TurnIndicator.sending => (Icons.arrow_upward, t.sending, c.infoText),
      TurnIndicator.thinking => (
        Icons.more_horiz,
        thought == null || thought!.trim().isEmpty ? t.thinking : t.thinkingAbout(heading: thought!.trim()),
        c.infoText,
      ),
      TurnIndicator.optimizing => (Icons.auto_fix_high, t.optimizing, c.infoText),
      TurnIndicator.muted => (Icons.mic_off_outlined, t.muted, c.warningText),
      TurnIndicator.preparing => (Icons.mic_none, t.preparing, c.infoText),
      TurnIndicator.unavailable => (Icons.mic_off_outlined, t.voiceOff, c.warningText),
      },
    };
    final busy = indicator == TurnIndicator.preparing || indicator == TurnIndicator.optimizing;
    return Semantics(
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: DecoratedBox(
          // Only the container is spooky; the icon, the label and the live state are untouched.
          decoration: context.isSpooky
              ? ShapeDecoration(
                  color: c.surfaceRaised,
                  shape: JaggedBorder(
                    side: BorderSide(color: c.brand.withValues(alpha: 0.6)),
                    chamfer: 6,
                    toothDepth: 4,
                    toothWidth: 12,
                  ),
                )
              : BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: BorderRadius.circular(DwinoRadius.pill),
                  border: Border.all(color: c.hairline),
                ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.md, vertical: DwinoSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  SizedBox.square(
                    dimension: 16,
                    child: Center(
                      child: SizedBox.square(
                        dimension: DwinoSpacing.md,
                        child: CircularProgressIndicator(strokeWidth: 2, color: color),
                      ),
                    ),
                  )
                else
                  Icon(icon, size: 16, color: color),
                const SizedBox(width: DwinoSpacing.xs),
                Text(label, style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
