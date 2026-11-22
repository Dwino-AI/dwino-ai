import 'package:dwino_ai/features/tutor/voice/turn_state_machine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

TurnEvent _event(int kind) => switch (kind % 14) {
  0 => const SpeechDetected(),
  1 => const SpeechDetected(confirmed: false),
  2 => const SpeechConfirmed(),
  3 => const SilenceReached(),
  4 => const DetectorVerdict(complete: true),
  5 => const DetectorVerdict(complete: false),
  6 => const UnfinishedTimeout(),
  7 => const MaxTurnReached(),
  8 => const MuteChanged(true),
  9 => const MuteChanged(false),
  10 => const BoardChanged(),
  11 => const SendStarted(),
  12 => const ReplyStarted(),
  _ => const TurnDone(),
};

void main() {
  // Feature: dwino-ai-platform, Property 10: Turn state machine behaviour
  property('Feature: dwino-ai-platform, Property 10: invariants hold for any event sequence', () {
    forAll(list(integer(min: 0, max: 13), minLength: 1, maxLength: 80), (kinds) {
      final m = TurnStateMachine();
      var openTurns = 0; // turns begun and not yet finalised, discarded or done
      var finalizedInTurn = 0;
      var judgementsSinceSilence = 0;
      var speechEverInTurn = false;

      for (final k in kinds) {
        final event = _event(k);
        final before = m.state;
        final wasMuted = m.muted;
        final effects = m.handle(event);

        final begins = effects.whereType<BeginTurn>().length;
        final judges = effects.whereType<RequestJudgement>().length;
        final finals = effects.whereType<FinalizeTurn>().length;
        final discards = effects.whereType<DiscardTurn>().length;

        // A turn starts only on speech start, from idle, and never while muted.
        if (begins > 0) {
          expect(event, isA<SpeechDetected>());
          expect(before, TurnState.idle);
          expect(wasMuted, isFalse);
          expect(begins, 1);
          openTurns++;
          finalizedInTurn = 0;
          speechEverInTurn = (event as SpeechDetected).confirmed;
        }
        if (event is SpeechConfirmed && m.capturingOrJudging) speechEverInTurn = true;
        if (event is SpeechDetected &&
            begins == 0 &&
            before.index >= TurnState.capturing.index &&
            before.index <= TurnState.judging.index) {
          expect(m.state, TurnState.capturing); // speech resumed keeps the same turn
        }

        // The detector is consulted only on the silence event, from capturing.
        if (judges > 0) {
          expect(event, isA<SilenceReached>());
          expect(before, TurnState.capturing);
          expect(judges, 1);
          judgementsSinceSilence++;
        }

        // An unfinished verdict keeps the same turn open and starts no finalisation.
        if (event is DetectorVerdict && !event.complete && before == TurnState.judging) {
          expect(m.state, TurnState.capturing);
          expect(finals, 0);
        }

        // Finalisation happens at most once per turn and only from an open turn.
        if (finals > 0) {
          expect(before == TurnState.capturing || before == TurnState.judging, isTrue);
          expect(finals, 1);
          expect(m.state, TurnState.finalizing);
          finalizedInTurn++;
          expect(finalizedInTurn, 1);
          expect(openTurns, 1);
          openTurns--;
        }

        // A discard needs no speech and no board change, and sends nothing.
        if (discards > 0) {
          expect(finals, 0);
          expect(m.state, TurnState.idle);
          expect(openTurns, 1);
          openTurns--;
        }

        if (event is TurnDone && before != TurnState.idle) {
          expect(m.state, TurnState.idle);
          openTurns = 0;
        }

        // At most one turn is active at a time.
        expect(openTurns, inInclusiveRange(0, 1));
        if (m.capturingOrJudging) expect(openTurns, 1);
        if (speechEverInTurn && finals == 0) {
          // A turn with speech is never discarded.
          expect(discards, 0);
        }
      }
      expect(judgementsSinceSilence, greaterThanOrEqualTo(0));
    });
  });

  property('Feature: dwino-ai-platform, Property 10: a turn with no speech and no board change is never sent', () {
    forAll(list(constantFrom([3, 4, 5, 6, 7, 8, 9]), minLength: 1, maxLength: 30), (kinds) {
      final m = TurnStateMachine();
      m.handle(const SpeechDetected(confirmed: false));
      var sent = false;
      for (final k in kinds) {
        if (_event(k) is SpeechConfirmed) continue;
        sent = sent || m.handle(_event(k)).any((e) => e is FinalizeTurn);
      }
      expect(sent, isFalse);
    });
  });
}
