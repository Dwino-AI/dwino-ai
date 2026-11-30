// ignore_for_file: prefer_initializing_formals
// Plays a Tutor reply as one strict queue of camera, animation and speech (design "Playback engine", Requirements
// 24.2, 24.3, 24.7 to 24.11, 24.14, Properties 3, 4, 17). Pure Dart: the board, the camera and the speech are
// injected.
import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;

import 'package:dwino_ai/features/tutor/ai/reply_parser.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/model/board_op.dart';
import 'package:dwino_ai/features/tutor/board/model/board_state.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/features/tutor/playback/action_translator.dart';
import 'package:dwino_ai/features/tutor/speech/speech_chunker.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';

/// How long a step waits for its own voice before it appears on the board anyway.
const Duration kSpeechReadyTimeout = Duration(seconds: 8);

/// What the engine does to the board and the camera. The session screen implements it with the board controller,
/// the camera director and the reveal animations; tests use a fake.
abstract interface class PlaybackBoard {
  BoardState get state;

  /// Applies an op to the board. Returns why it was skipped, or null when it changed the board.
  SkipReason? apply(BoardOp op);

  /// A new reply starts: automatic camera framing is allowed again (until the Student takes the camera).
  void beginReply();

  /// Moves the camera to show [rect]. Does nothing while the Student has the camera.
  Future<void> frame(BRect rect);

  /// Animates the elements [ids] in over [duration]. Completes when done, or at once when [freeze] is called.
  Future<void> reveal(List<String> ids, Duration duration);

  void showPointer(Pt at, String? label);
  void clearPointer();

  /// Stops the camera and every reveal where they are. Drawn content stays.
  void freeze();
}

/// One step of a reply: spoken text, or a board action with optional speech.
class PlayStep {
  /// The index of the item in the reply.
  final int itemIndex;
  final ReplyItem item;
  final List<String> chunks;
  const PlayStep(this.itemIndex, this.item, this.chunks);

  String get label => switch (item) {
    ReplyAction(:final action) => action.name,
    _ => 'speech',
  };
}

/// What was playing when the Student halted the Tutor (design "Suspend"). One at a time.
class SuspendedPlayback {
  /// The interrupted step and every step after it.
  final List<PlayStep> steps;

  /// The chunk of the first step to restart from.
  final int chunk;

  /// Whether the board part of the first step was already applied (it is not applied again).
  final bool firstApplied;

  /// Names of the actions that finished before the halt.
  final List<String> completedActions;
  const SuspendedPlayback({
    required this.steps,
    required this.chunk,
    required this.firstApplied,
    required this.completedActions,
  });

  int get interruptedActionIndex => steps.first.itemIndex;

  /// The chunk that was playing, or an empty string when none was.
  String get interruptedChunk => chunk < steps.first.chunks.length ? steps.first.chunks[chunk] : '';

  /// Steps that had not started when the halt came.
  int get stepsRemaining => steps.length - 1;
}

/// What the Tutor is doing on the board or out loud right now, for the status pill.
enum TutorActivity { speaking, writingText, writingMath, plotting, drawing, editing, pointing }

/// The activity of a step while its board action runs, or null for a camera move (it has no activity of its own).
TutorActivity? activityOf(ReplyItem item) => switch (item) {
  ReplyAction(action: final BoardAction a) => switch (a) {
    WriteText() => TutorActivity.writingText,
    WriteMath() => TutorActivity.writingMath,
    PlotFunction() => TutorActivity.plotting,
    DrawSvg() || MarkLandmarks() => TutorActivity.drawing,
    EditTutorElement() || RemoveTutorElement() => TutorActivity.editing,
    PointAt() => TutorActivity.pointing,
    FocusViewport() => null,
  },
  _ => TutorActivity.speaking,
};

class PlaybackResult {
  /// Every step ran to its end.
  final bool completed;

  /// Set when the run was halted: what is left to play.
  final SuspendedPlayback? suspended;

  /// Actions applied, by name, in order.
  final List<String> applied;

  /// Codes of the actions that were skipped (never content).
  final List<String> skipped;
  const PlaybackResult({required this.completed, this.suspended, this.applied = const [], this.skipped = const []});
}

class PlaybackEngine {
  final PlaybackBoard _board;
  final SpeechRunner _speech;
  final ContentPolicy _policy;

  /// Told about each skipped action: its name and the reason code.
  final void Function(String action, String code)? onSkipped;

  /// Told about each applied action: its name and its index in the reply.
  final void Function(String action, int itemIndex)? onApplied;

  /// Told about each spoken chunk with the index of the reply item it belongs to.
  final void Function(SpokenChunk chunk, int itemIndex)? onSpoken;
  _Run? _run;
  Future<PlaybackResult>? _running;

  final ValueNotifier<TutorActivity?> _activity = ValueNotifier(null);

  /// What the playing step does now, or null when nothing plays.
  ValueListenable<TutorActivity?> get activity => _activity;

  void _setActivity(_Run run, TutorActivity? value) {
    if (_run == run && !run.halted) _activity.value = value;
  }

  PlaybackEngine({
    required PlaybackBoard board,
    required SpeechRunner speech,
    ContentPolicy policy = const ContentPolicy(),
    this.onSkipped,
    this.onApplied,
    this.onSpoken,
  }) : _board = board,
       _speech = speech,
       _policy = policy;

  bool get isPlaying => _run != null;

  /// The steps of [items]: spoken text and board actions. Other tools (notes, search, resume) are handled by the
  /// session controller, not played.
  ///
  /// With [split] false the text of a step is one chunk, which sends cloud speech one request per step.
  static List<PlayStep> stepsOf(List<ReplyItem> items, {bool split = true}) {
    List<String> chunksOf(String text) => split ? SpeechChunker.split(text) : [if (text.trim().isNotEmpty) text.trim()];
    final steps = <PlayStep>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item is ReplySpeech) {
        steps.add(PlayStep(i, item, chunksOf(item.text)));
      } else if (item is ReplyAction && item.action is BoardAction) {
        final speech = (item.action as BoardAction).speech;
        steps.add(PlayStep(i, item, speech == null ? const [] : chunksOf(speech)));
      }
    }
    return steps;
  }

  PrefetchingSpeech? get _prefetching => _speech is PrefetchingSpeech ? _speech : null;

  /// Plays [items], then [thenResume] when given (a `resume_explanation` re-enters the suspended steps after the
  /// reply's own).
  Future<PlaybackResult> play(List<ReplyItem> items, {int turn = 0, SuspendedPlayback? thenResume}) {
    final plan = [for (final s in stepsOf(items, split: _prefetching?.splitsText ?? true)) _Planned(s)];
    final resumed = thenResume;
    if (resumed != null) {
      for (var i = 0; i < resumed.steps.length; i++) {
        plan.add(
          _Planned(resumed.steps[i], chunk: i == 0 ? resumed.chunk : 0, applied: i == 0 && resumed.firstApplied),
        );
      }
    }
    return _start(plan, turn, resumed?.completedActions ?? const []);
  }

  /// Plays what a halt left: the interrupted chunk first, then the rest, exactly once (design "False trigger").
  Future<PlaybackResult> resume(SuspendedPlayback suspended, {int turn = 0}) {
    final plan = [
      for (var i = 0; i < suspended.steps.length; i++)
        _Planned(suspended.steps[i], chunk: i == 0 ? suspended.chunk : 0, applied: i == 0 && suspended.firstApplied),
    ];
    return _start(plan, turn, suspended.completedActions);
  }

  Future<PlaybackResult> _start(List<_Planned> plan, int turn, List<String> alreadyDone) {
    final previous = _running;
    final run = _run = _Run();
    return _running = () async {
      if (previous != null) await previous; // runs never overlap
      _board.beginReply();
      return _execute(run, plan, turn, alreadyDone);
    }();
  }

  /// Halts playback: audio stops, the camera and animations freeze, pointers go. Drawn content stays. Returns what
  /// is left to play, or null when nothing was playing (Requirement 24.10).
  Future<SuspendedPlayback?> suspend() async {
    final run = _run;
    final running = _running;
    if (run == null || running == null) return null;
    run.halt();
    _activity.value = null;
    await _speech.cancel();
    _board.freeze();
    _board.clearPointer();
    return (await running).suspended;
  }

  Future<PlaybackResult> _execute(_Run run, List<_Planned> plan, int turn, List<String> alreadyDone) async {
    final done = [...alreadyDone];
    final applied = <String>[];
    final skipped = <String>[];
    try {
      for (var i = 0; i < plan.length; i++) {
        if (run.halted) return _halted(plan, i, done, applied, skipped);
        final step = plan[i];
        _prefetchAhead(plan, i + 1);
        await _step(run, step, turn, applied, skipped);
        // A step that had finished when the halt came is not played again.
        final finished = step.applied && step.chunk >= step.step.chunks.length;
        if (finished) done.add(step.step.label);
        if (run.halted) return _halted(plan, finished ? i + 1 : i, done, applied, skipped);
      }
      return PlaybackResult(completed: true, applied: applied, skipped: skipped);
    } finally {
      if (_run == run) {
        _run = null;
        _activity.value = null;
      }
    }
  }

  PlaybackResult _halted(List<_Planned> plan, int i, List<String> done, List<String> applied, List<String> skipped) {
    if (i >= plan.length) return PlaybackResult(completed: true, applied: applied, skipped: skipped);
    final first = plan[i];
    return PlaybackResult(
      completed: false,
      applied: applied,
      skipped: skipped,
      suspended: SuspendedPlayback(
        steps: [for (final p in plan.sublist(i)) p.step],
        chunk: first.chunk,
        firstApplied: first.applied,
        completedActions: List.unmodifiable(done),
      ),
    );
  }

  Future<void> _step(_Run run, _Planned p, int turn, List<String> applied, List<String> skipped) async {
    final item = p.step.item;
    final hasSpeech = p.chunk < p.step.chunks.length;
    if (item is ReplySpeech) {
      p.applied = true; // nothing to apply to the board
      _setActivity(run, TutorActivity.speaking);
      await _speak(run, p);
      return;
    }
    final action = (item as ReplyAction).action as BoardAction;
    // A step already applied before a halt only has its speech left; a camera move shows as speaking.
    final speaking = hasSpeech ? TutorActivity.speaking : null;
    _setActivity(run, p.applied ? speaking : (activityOf(item) ?? speaking));
    var animation = Future<void>.value();
    if (!p.applied) {
      // The voice of this step starts being made now, while the camera moves, so the step and its voice start
      // together. A step without explanation_speech does not wait for anything.
      _ensurePrefetch(p);
      final effect = translateAction(action, _board.state, turn: turn, policy: _policy);
      switch (effect) {
        case RejectedEffect(:final code):
          skipped.add(code);
          onSkipped?.call(action.name, code);
          p.applied = true;
        case CameraEffect(:final rect):
          p.applied = true;
          await _awaitVoice(p);
          if (run.halted) return;
          applied.add(action.name);
          onApplied?.call(action.name, p.step.itemIndex);
          animation = _board.frame(rect);
        case PointerEffect(:final at, :final label, :final frame):
          await _board.frame(frame);
          await _awaitVoice(p);
          if (run.halted) return;
          _board.showPointer(at, label);
          p.applied = true;
          applied.add(action.name);
          onApplied?.call(action.name, p.step.itemIndex);
          // The pointer stays while the Tutor speaks, and at least a moment when it says nothing.
          await Future.wait([_speak(run, p), _board.reveal(const [], const Duration(milliseconds: 800))]);
          if (!run.halted) _board.clearPointer();
          return;
        case OpsEffect(:final ops, :final frame, :final revealIds, :final reveal):
          if (frame != null) await _board.frame(frame);
          await _awaitVoice(p);
          if (run.halted) return;
          var any = false;
          for (final op in ops) {
            final why = _board.apply(op);
            if (why == null) {
              any = true;
            } else {
              skipped.add(why.name);
              onSkipped?.call(action.name, why.name);
            }
          }
          p.applied = true;
          if (any) {
            applied.add(action.name);
            onApplied?.call(action.name, p.step.itemIndex);
            if (revealIds.isNotEmpty && reveal > Duration.zero) animation = _board.reveal(revealIds, reveal);
          }
      }
    }
    // The action's speech runs while it animates; both finish before the next step. Once the drawing is done and
    // the Tutor is still talking, the status says so.
    final drawn = animation.then((_) {
      if (p.chunk < p.step.chunks.length) _setActivity(run, TutorActivity.speaking);
    });
    await Future.wait([drawn, _speak(run, p)]);
  }

  /// Starts making the voice of the step after [index], when the speech is not split: its audio is one request and
  /// can be ready by the time the step before it ends.
  void _prefetchAhead(List<_Planned> plan, int index) {
    if (index >= plan.length) return;
    final pf = _prefetching;
    if (pf == null || pf.splitsText) return; // local synthesis runs one chunk at a time
    _ensurePrefetch(plan[index]);
  }

  void _ensurePrefetch(_Planned p) {
    final pf = _prefetching;
    if (pf == null || p.prefetch != null || p.chunk >= p.step.chunks.length) return;
    p.prefetch = pf.prefetch(p.step.chunks.sublist(p.chunk));
  }

  /// Waits until the first audio of the step exists (or failed, or took too long). Steps without speech do not wait.
  Future<void> _awaitVoice(_Planned p) async {
    final prefetch = p.prefetch;
    if (prefetch == null) return;
    await prefetch.ready.timeout(kSpeechReadyTimeout, onTimeout: () {});
  }

  Future<void> _speak(_Run run, _Planned p) async {
    if (p.chunk >= p.step.chunks.length) return;
    final chunks = p.step.chunks.sublist(p.chunk);
    final prefetch = p.prefetch;
    p.prefetch = null;
    void spoken(SpokenChunk c) => onSpoken?.call(c, p.step.itemIndex);
    final speech = _speech;
    final outcome = speech is PrefetchingSpeech
        ? await speech.speak(chunks, onSpoken: spoken, prefetched: prefetch)
        : await speech.speak(chunks, onSpoken: spoken);
    if (outcome.completed) {
      p.chunk = p.step.chunks.length;
    } else {
      // The chunk that was playing restarts on resume; chunks before it are done.
      p.chunk += outcome.interruptedChunk ?? 0;
    }
  }
}

class _Planned {
  final PlayStep step;
  int chunk;
  bool applied;

  /// The voice of the step, being made ahead of time.
  SpeechPrefetch? prefetch;
  _Planned(this.step, {this.chunk = 0, this.applied = false});
}

class _Run {
  bool halted = false;
  void halt() => halted = true;
}
