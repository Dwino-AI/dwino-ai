// Student turn state machine (Requirement 22, design "TurnStateMachine", Property 10). Pure Dart, deterministic.
//
//   idle -speech detected-> capturing
//   capturing -speechEnd(1 s silence)-> judging
//   judging -detector complete-> finalizing | -detector incomplete-> capturing
//   capturing/judging -unfinished timeout, max length, mute-> finalizing
//   finalizing -> idle (silent discard) | stays until the driver reports the send
//   finalizing -sendStarted-> sending -replyStarted-> thinking -turnDone-> idle
//
// The machine owns no timers and no audio. It returns [TurnEffect]s that a driver carries out, and the driver
// feeds the outcomes back as events, so every behaviour here is testable without a clock or a model.

enum TurnState { idle, capturing, judging, finalizing, sending, thinking }

enum FinalizeReason { detectorComplete, unfinishedTimeout, maxLength, mute }

sealed class TurnEvent {
  const TurnEvent();
}

/// The VAD confirmed speech. [confirmed] false opens a tentative turn that only counts as speech once
/// [SpeechConfirmed] arrives.
final class SpeechDetected extends TurnEvent {
  final bool confirmed;
  const SpeechDetected({this.confirmed = true});
}

final class SpeechConfirmed extends TurnEvent {
  const SpeechConfirmed();
}

/// 1 second of trailing silence (the VAD's end event).
final class SilenceReached extends TurnEvent {
  const SilenceReached();
}

/// The Turn_Detector (or its silence-timeout fallback) answered.
final class DetectorVerdict extends TurnEvent {
  final bool complete;
  const DetectorVerdict({required this.complete});
}

final class UnfinishedTimeout extends TurnEvent {
  const UnfinishedTimeout();
}

final class MaxTurnReached extends TurnEvent {
  const MaxTurnReached();
}

final class MuteChanged extends TurnEvent {
  final bool muted;
  const MuteChanged(this.muted);
}

/// The Whiteboard changed while a turn is open.
final class BoardChanged extends TurnEvent {
  const BoardChanged();
}

/// The driver finished encoding and persisting and began the request.
final class SendStarted extends TurnEvent {
  const SendStarted();
}

final class ReplyStarted extends TurnEvent {
  const ReplyStarted();
}

/// The turn is over: reply handled, ignored, failed or abandoned.
final class TurnDone extends TurnEvent {
  const TurnDone();
}

sealed class TurnEffect {
  const TurnEffect();
}

/// Start the spool with the pre-roll, start the frame sampler, arm the max-length timer.
final class BeginTurn extends TurnEffect {
  const BeginTurn();
}

final class CancelUnfinishedTimer extends TurnEffect {
  const CancelUnfinishedTimer();
}

/// Run the Turn_Detector on the audio of the turn.
final class RequestJudgement extends TurnEffect {
  const RequestJudgement();
}

/// Arm the unfinished-turn timer, measured from the last speech.
final class StartUnfinishedTimer extends TurnEffect {
  const StartUnfinishedTimer();
}

/// Stop capture, encode and send. Emitted exactly once per turn.
final class FinalizeTurn extends TurnEffect {
  final FinalizeReason reason;
  const FinalizeTurn(this.reason);
}

/// Throw the turn away without sending anything (no speech and no board change).
final class DiscardTurn extends TurnEffect {
  const DiscardTurn();
}

class TurnStateMachine {
  TurnState _state = TurnState.idle;
  bool _hasSpeech = false;
  bool _boardChanged = false;
  bool _muted = false;

  TurnState get state => _state;
  bool get muted => _muted;
  bool get hasSpeech => _hasSpeech;

  /// A turn is open while it is being captured or judged.
  bool get capturingOrJudging => _state == TurnState.capturing || _state == TurnState.judging;

  /// Applies [event] and returns what the driver must do, in order.
  List<TurnEffect> handle(TurnEvent event) {
    switch (event) {
      case MuteChanged(:final muted):
        _muted = muted;
        // Muting ends a turn that is being captured: sent if speech exists, otherwise discarded (Requirement 22.9).
        return muted && capturingOrJudging ? _finalize(FinalizeReason.mute) : const [];

      case SpeechDetected(:final confirmed):
        if (_muted) return const [];
        if (_state == TurnState.idle) {
          _state = TurnState.capturing;
          _hasSpeech = confirmed;
          _boardChanged = false;
          return const [BeginTurn()];
        }
        if (capturingOrJudging) {
          // Speech resumed: the same turn stays open and any pending unfinished timeout is cancelled. A verdict
          // that is still being computed is ignored when it arrives, because the state is `capturing` again.
          _state = TurnState.capturing;
          _hasSpeech = _hasSpeech || confirmed;
          return const [CancelUnfinishedTimer()];
        }
        return const []; // finalizing, sending, thinking: a turn is already in progress.

      case SpeechConfirmed():
        if (capturingOrJudging) _hasSpeech = true;
        return const [];

      case BoardChanged():
        if (capturingOrJudging) _boardChanged = true;
        return const [];

      case SilenceReached():
        if (_state != TurnState.capturing) return const [];
        _state = TurnState.judging;
        return const [RequestJudgement()];

      case DetectorVerdict(:final complete):
        if (_state != TurnState.judging) return const []; // stale verdict
        if (complete) return _finalize(FinalizeReason.detectorComplete);
        _state = TurnState.capturing; // the same turn stays open
        return const [StartUnfinishedTimer()];

      case UnfinishedTimeout():
        return capturingOrJudging ? _finalize(FinalizeReason.unfinishedTimeout) : const [];

      case MaxTurnReached():
        return capturingOrJudging ? _finalize(FinalizeReason.maxLength) : const [];

      case SendStarted():
        if (_state == TurnState.finalizing) _state = TurnState.sending;
        return const [];

      case ReplyStarted():
        if (_state == TurnState.sending || _state == TurnState.finalizing) _state = TurnState.thinking;
        return const [];

      case TurnDone():
        if (_state == TurnState.idle) return const [];
        _state = TurnState.idle;
        _hasSpeech = false;
        _boardChanged = false;
        return const [];
    }
  }

  List<TurnEffect> _finalize(FinalizeReason reason) {
    if (!_hasSpeech && !_boardChanged) {
      // No detected speech and no board change: back to listening without sending (Requirement 22.8).
      _state = TurnState.idle;
      return const [CancelUnfinishedTimer(), DiscardTurn()];
    }
    _state = TurnState.finalizing;
    return [const CancelUnfinishedTimer(), FinalizeTurn(reason)];
  }
}
