// The True_False_Game screen (Requirement 42.8, 37). Route: /w/:workspaceId/tools/game.
//
// The screen only renders the state of `TrueFalseGame` and forwards the Student's input to it. Before every model call
// the app draws the correct answer (a truth value, or the index of the correct option) and seals it in the state; the
// model never reports a verdict. A finished round (10 items) is stored as one Companion_Tool result with the class of
// the models that wrote it.
import 'dart:async';

import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/design/spooky/haunting_logic.dart';
import 'package:dwino_ai/core/design/spooky/haunting_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart' show pastSummaryProvider, sessionListProvider;
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/model_variant_label.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/session_picker.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:dwino_ai/features/companion/companion_widgets.dart';
import 'package:dwino_ai/features/companion/game/game_prompts.dart';
import 'package:dwino_ai/features/companion/game/game_providers.dart';
import 'package:dwino_ai/features/companion/game/game_round.dart';
import 'package:dwino_ai/features/companion/game/game_state.dart';
import 'package:dwino_ai/core/widgets/confirm_cost.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

class GamePage extends ConsumerStatefulWidget {
  final String workspaceId;
  const GamePage({super.key, required this.workspaceId});

  @override
  ConsumerState<GamePage> createState() => _GamePageState();
}

class _GamePageState extends ConsumerState<GamePage> {
  final _subject = TextEditingController();
  final _question = TextEditingController();
  final _reason = TextEditingController();
  final _actual = TextEditingController();

  late TrueFalseGame _game;
  GameMode _mode = GameMode.tutorAsks;

  /// A model call is running. The game state then holds the sealed correct answer.
  bool _busy = false;
  String? _error;
  String? _questionProblem;

  /// The item scored last, shown until the next item starts.
  GameClaim? _feedback;

  /// The Student's judgement of the Tutor's answer, before it is submitted.
  bool? _judgement;

  /// The models that wrote the claims of this round: the cloud when any call ran there.
  bool _usedCloud = false;
  String? _cloudModelId;

  bool _costAccepted = false;
  bool _saving = false;
  String? _saveError;
  CompanionResult? _saved;

  /// A processed session chosen as the subject of a Tutor-asks round (Requirement 42.13).
  String? _sessionId;

  /// The switch of the recent study context. It applies to this visit only (Requirement 42.15).
  bool _useContext = true;

  /// What the round was started with. Read once when a round starts, so every item of the round uses the same subject.
  String? _sessionMaterial;
  String? _contextBlock;

  /// The subject label stored with the round: the chosen session's title, or the typed subject.
  String? _subjectLabel;

  /// A stored round the Student opened.
  ({CompanionResult result, GameRound round})? _viewing;

  String get _workspaceId => widget.workspaceId;

  @override
  void initState() {
    super.initState();
    _game = TrueFalseGame.start(scores: ref.read(gameScoresProvider));
  }

  @override
  void dispose() {
    _subject.dispose();
    _question.dispose();
    _reason.dispose();
    _actual.dispose();
    super.dispose();
  }

  CompanionController get _controller => ref.read(companionControllerProvider);

  /// The Student is asked about the cost of a cloud call once per round.
  Future<bool> _confirm(int cost) async {
    if (_costAccepted) return true;
    if (!mounted) return false;
    final ok = await confirmCost(context, cost);
    _costAccepted = ok;
    return ok;
  }

  /// Runs one model call. Returns the value, or null after the failure was shown or the Student declined.
  Future<T?> _call<T>(
    String prompt,
    Map<String, Object?> schema,
    T? Function(String) parse, {
    bool showError = true,
  }) async {
    final t = context.tr;
    final call = await _controller.askGame<T>(
      prompt: prompt,
      schema: schema,
      parse: parse,
      workspaceId: _workspaceId,
      confirm: _confirm,
    );
    if (!mounted) return null;
    switch (call) {
      case GameCallDone(:final value, :final producedBy, :final modelId):
        if (producedBy == ProducedBy.cloud) {
          _usedCloud = true;
          _cloudModelId = modelId ?? _cloudModelId;
        }
        return value;
      case GameCallFailed(:final error):
        if (showError) _error = error.message(t);
      case GameCallDeclined():
        break;
    }
    return null;
  }

  /// Reads the subject material of a new Tutor-asks round: the chosen session's summary, or else the recent study
  /// context. Returns false after showing why the round cannot start.
  Future<bool> _resolveSubject() async {
    final typed = _subject.text.trim();
    _sessionMaterial = null;
    _contextBlock = null;
    _subjectLabel = typed.isEmpty ? null : typed;
    final id = _sessionId;
    if (id != null) {
      SessionSummary? summary;
      try {
        summary = await ref.read(pastSummaryProvider(id).future);
      } on Object {
        summary = null;
      }
      if (!mounted) return false;
      if (summary == null) {
        setState(() => _error = context.tr.core.widgets.sessionPicker.failed);
        return false;
      }
      _sessionMaterial = [summary.text, ...summary.highlights].join('\n');
      final items = ref.read(sessionListProvider(_workspaceId)).value?.items ?? const [];
      for (final item in items) {
        if (item.id == id) _subjectLabel = item.title;
      }
    } else if (_useContext) {
      try {
        final c = await ref.read(recentStudyContextProvider(_workspaceId).future);
        if (!c.isEmpty) _contextBlock = c.block;
      } on Object {
        // Without the context the round is built as before.
      }
    }
    return mounted;
  }

  /// Starts the next item of the round (or a new round).
  Future<void> _start() async {
    final text = _question.text.trim();
    if (_mode == GameMode.studentAsks && text.isEmpty) {
      setState(() => _questionProblem = context.tr.companion.gameTool.questionEmpty);
      return;
    }
    if (_mode == GameMode.tutorAsks && (_game.roundOver || _game.claimsInRound == 0)) {
      setState(() {
        _busy = true;
        _error = null;
      });
      final ok = await _resolveSubject();
      if (!mounted) return;
      if (!ok) {
        setState(() => _busy = false);
        return;
      }
    }
    if (_game.roundOver || _game.mode != _mode) {
      _game = _game.startRound(_mode);
      _usedCloud = false;
      _cloudModelId = null;
      _costAccepted = false;
      _saved = null;
      _saveError = null;
    }
    final draw = ref.read(gameDrawProvider);
    final recent = _game.recentClaims;
    final key = _mode == GameMode.tutorAsks ? draw.tutorKey() : null;
    final truth = _mode == GameMode.studentAsks ? draw.studentTruth() : false;
    setState(() {
      _error = null;
      _questionProblem = null;
      _feedback = null;
      _judgement = null;
      _busy = true;
      _game = key != null ? _game.sealTutorQuestion(key) : _game.askQuestion(question: text, truth: truth);
    });
    final TrueFalseGame next;
    if (key != null) {
      final out = await _call(
        buildTutorQuestionPrompt(
          key: key,
          recent: recent,
          subject: _subject.text,
          sessionMaterial: _sessionMaterial,
          studyContext: _contextBlock,
        ),
        tutorQuestionSchema(key.type),
        (t) => parseTutorQuestion(t, type: key.type),
      );
      if (!mounted) return;
      next = out == null
          ? _game.discardPending()
          : _game.receiveTutorQuestion(question: out.question, options: out.options, explanation: out.explanation);
    } else {
      final out = await _call(
        buildTutorAnswerPrompt(question: text, truth: truth, recent: recent, subject: _subject.text),
        kTutorAnswerSchema,
        parseTutorAnswer,
      );
      if (!mounted) return;
      next = out == null
          ? _game.discardPending()
          : _game.receiveTutorAnswer(answer: out.answer, explanation: out.explanation);
    }
    setState(() {
      _busy = false;
      _game = next;
      // The question belongs to the claim that now waits for a judgement; the next one starts empty.
      if (next.phase == GamePhase.awaitingJudgement) _question.clear();
    });
  }

  void _answerTrueFalse(bool saysTrue) {
    setState(() => _game = _game.answerTutorTrueFalse(saysTrue));
    _afterClaim();
  }

  void _answerChoice(int index) {
    setState(() => _game = _game.answerTutorChoice(index));
    _afterClaim();
  }

  Future<void> _submitJudgement() async {
    final says = _judgement;
    if (says == null) return;
    var next = _game.judge(saysTrue: says, reason: _reason.text, actualAnswer: _actual.text);
    if (next.needsValidation) {
      final p = next.pending!;
      setState(() {
        _game = next;
        _busy = true;
        _error = null;
      });
      final valid = await _call(
        buildReasonValidationPrompt(
          question: p.question!,
          tutorAnswer: p.tutorAnswer!,
          reason: p.reason!,
          actualAnswer: p.actualAnswer!,
        ),
        kReasonValidationSchema,
        parseReasonValidation,
        showError: false,
      );
      if (!mounted) return;
      // A check that failed or could not run scores the claim without the bonus.
      next = next.completeValidation(reasonValid: valid ?? false);
    }
    setState(() {
      _busy = false;
      _game = next;
    });
    _afterClaim();
  }

  void _afterClaim() {
    setState(() {
      _feedback = _game.history.last;
      _judgement = null;
      _reason.clear();
      _actual.clear();
    });
    if (_game.roundOver) unawaited(_saveRound());
  }

  Future<void> _saveRound() async {
    final claims = _game.history.sublist(_game.history.length - kClaimsPerRound);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final result = await _controller.saveGameRound(
      GameRound(mode: _game.mode, score: _game.score, claims: claims),
      workspaceId: _workspaceId,
      producedBy: _usedCloud ? ProducedBy.cloud : ProducedBy.onDevice,
      modelId: _cloudModelId,
      subject: _game.mode == GameMode.tutorAsks ? _subjectLabel : null,
    );
    if (!mounted) return;
    final t = context.tr;
    setState(() {
      _saving = false;
      switch (result) {
        case CompanionCompleted(:final result):
          _saved = result;
        case CompanionFailed(:final error):
          _saveError = error.message(t);
        case CompanionDeclined():
          break;
      }
    });
    if (result is CompanionCompleted) ref.invalidate(companionResultsProvider(_workspaceId, CompanionTool.game));
  }

  void _open(CompanionResult result) {
    final output = _controller.decode(result);
    setState(() {
      if (output is GameRoundOutput) {
        _viewing = (result: result, round: output.round);
        _error = null;
      } else {
        _error = context.tr.companion.saved.unreadable;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion;
    final gate = ref.watch(companionRunGateProvider);
    final viewing = _viewing;
    return HauntingStage(
      state: _hauntingState(),
      child: ContentFrame(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DwinoSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ToolHeader(workspaceId: _workspaceId, title: t.game, hint: t.gameHint),
              const SizedBox(height: DwinoSpacing.lg),
              if (!gate.online) ...[
                StatusBanner(kind: StatusKind.warning, message: t.offlineCloud),
                const SizedBox(height: DwinoSpacing.lg),
              ],
              if (_error != null) ...[
                StatusBanner(kind: StatusKind.danger, message: _error!, onDismiss: () => setState(() => _error = null)),
                const SizedBox(height: DwinoSpacing.lg),
              ],
              if (viewing != null)
                _review(viewing.result, viewing.round)
              else ...[
                _scoreCard(),
                const SizedBox(height: DwinoSpacing.lg),
                if (_feedback != null && !_busy) ...[
                  _ClaimCard(claim: _feedback!),
                  const SizedBox(height: DwinoSpacing.lg),
                ],
                _playArea(gate),
              ],
              const SizedBox(height: DwinoSpacing.xl),
              SavedResultsSection(workspaceId: _workspaceId, tool: CompanionTool.game, onOpen: _open),
            ],
          ),
        ),
      ),
    );
  }

  /// The spooky dread of the round on screen: it follows the claims scored so far and turns to the results effect when
  /// the round is over. A stored round that is open shows its own.
  HauntingState _hauntingState() {
    final viewing = _viewing;
    if (viewing != null) {
      final trail = hauntingTrail([for (final c in viewing.round.claims) c.outcome.isGood]);
      return HauntingState(dread: trail.last, finale: true);
    }
    final done = _game.claimsInRound.clamp(0, _game.history.length);
    if (done == 0) return HauntingState.idle;
    final claims = _game.history.sublist(_game.history.length - done);
    final trail = hauntingTrail([for (final c in claims) c.outcome.isGood]);
    return HauntingState(dread: trail.last, finale: _game.roundOver);
  }

  Widget _scoreCard() {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    final inRound = _game.roundOver ? kClaimsPerRound : (_game.claimsInRound + 1).clamp(1, kClaimsPerRound);
    final haunting = _hauntingState();
    return SectionCard(
      spookyIndex: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(g.score(score: _game.score), style: theme.textTheme.titleLarge),
                ),
              ),
              Text(
                g.questionOf(current: inRound, total: kClaimsPerRound),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          if (context.isSpooky && haunting.active) ...[
            const SizedBox(height: DwinoSpacing.md),
            HauntingMeter(dread: haunting.dread),
          ],
        ],
      ),
    );
  }

  Widget _playArea(CompanionRunGate gate) {
    final g = context.tr.companion.gameTool;
    if (_busy) {
      return SectionCard(
        spookyIndex: 1,
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(width: DwinoSpacing.md),
              Expanded(child: Text(g.thinking)),
            ],
          ),
        ),
      );
    }
    return switch (_game.phase) {
      GamePhase.ready || GamePhase.roundOver => _startArea(gate),
      GamePhase.awaitingStudentAnswer => _questionArea(),
      GamePhase.awaitingJudgement => _judgeArea(),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _startArea(CompanionRunGate gate) {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    final fresh = _game.roundOver || _game.claimsInRound == 0;
    final label = _game.roundOver ? g.newRound : (_game.claimsInRound == 0 ? g.startRound : g.nextQuestion);
    final canStart = gate.canStart(imageInput: false) && !_saving;
    return SectionCard(
      spookyIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_game.roundOver) ...[_roundSummary(), const SizedBox(height: DwinoSpacing.lg)],
          if (fresh) ...[
            Text(g.modeLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: DwinoSpacing.sm),
            SegmentedChoice<GameMode>(
              options: [
                ChoiceOption(value: GameMode.tutorAsks, label: g.modeTutor),
                ChoiceOption(value: GameMode.studentAsks, label: g.modeStudent),
              ],
              value: _mode,
              onChanged: (m) => setState(() {
                _mode = m;
                _questionProblem = null;
              }),
            ),
            const SizedBox(height: DwinoSpacing.sm),
            Text(_mode == GameMode.tutorAsks ? g.modeTutorHint : g.modeStudentHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: DwinoSpacing.lg),
          ],
          if (_mode == GameMode.studentAsks) ...[
            TextField(
              controller: _question,
              minLines: 2,
              maxLines: 5,
              maxLength: kGameMaxStudentChars,
              decoration: InputDecoration(labelText: g.questionLabel, errorText: _questionProblem),
              onChanged: (_) => setState(() => _questionProblem = null),
            ),
          ] else if (fresh) ...[
            TextField(
              controller: _subject,
              enabled: _sessionId == null,
              maxLength: kGameMaxStudentChars,
              decoration: InputDecoration(labelText: g.subjectLabel),
            ),
            const SizedBox(height: DwinoSpacing.md),
            ProcessedSessionPicker(
              workspaceId: _workspaceId,
              selectedId: _sessionId,
              label: g.sessionPickLabel,
              clearable: true,
              onChanged: (v) => setState(() => _sessionId = v),
            ),
            if (_sessionId == null) ...[
              const SizedBox(height: DwinoSpacing.md),
              StudyContextLine(
                workspaceId: _workspaceId,
                enabled: _useContext,
                onChanged: (v) => setState(() => _useContext = v),
              ),
            ],
          ],
          const SizedBox(height: DwinoSpacing.md),
          if (!_game.roundOver) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ModelVariantLabel(variant: gate.expectedVariant, subject: context.tr.modelVariant.expected),
            ),
            const SizedBox(height: DwinoSpacing.sm),
          ],
          PrimaryButton(label: _mode == GameMode.studentAsks ? g.ask : label, onPressed: canStart ? _start : null),
        ],
      ),
    );
  }

  Widget _roundSummary() {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    final saved = _saved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HauntingVerdict(tier: _hauntingState().tier),
        Semantics(header: true, child: Text(g.roundDone, style: theme.textTheme.titleMedium)),
        const SizedBox(height: DwinoSpacing.xs),
        Text(g.roundSummary(total: kClaimsPerRound, score: _game.score)),
        const SizedBox(height: DwinoSpacing.sm),
        if (_saving) const LinearProgressIndicator(),
        if (saved != null) ...[
          Row(
            children: [ProducedByBadge(producedBy: saved.producedBy, modelId: saved.modelId)],
          ),
          if (saved.id.isEmpty) Text(context.tr.companion.result.savePending, style: theme.textTheme.bodySmall),
        ],
        if (_saveError != null) ...[
          StatusBanner(kind: StatusKind.danger, message: '${g.saveFailed} $_saveError'),
          const SizedBox(height: DwinoSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: SecondaryButton(label: g.saveRetry, onPressed: () => unawaited(_saveRound())),
          ),
        ],
      ],
    );
  }

  Widget _questionArea() {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    final p = _game.pending!;
    final choice = p.type == GameQuestionType.multipleChoice;
    return SectionCard(
      spookyIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(g.tutorQuestionTitle, style: theme.textTheme.labelLarge),
          const SizedBox(height: DwinoSpacing.xs),
          Text(p.text!, style: context.tokens.emphasis),
          const SizedBox(height: DwinoSpacing.lg),
          Text(choice ? g.choicePrompt : g.trueFalsePrompt, style: theme.textTheme.labelLarge),
          const SizedBox(height: DwinoSpacing.sm),
          if (choice)
            for (var i = 0; i < p.options.length; i++) ...[
              if (i > 0) const SizedBox(height: DwinoSpacing.sm),
              OptionCard(
                title: p.options[i],
                description: '',
                longTitle: true,
                selected: false,
                onTap: () => _answerChoice(i),
              ),
            ]
          else
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(label: g.isTrue, onPressed: () => _answerTrueFalse(true)),
                ),
                const SizedBox(width: DwinoSpacing.md),
                Expanded(
                  child: PrimaryButton(label: g.isFalse, onPressed: () => _answerTrueFalse(false)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _judgeArea() {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    final p = _game.pending!;
    return SectionCard(
      spookyIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(g.yourQuestion, style: theme.textTheme.labelLarge),
          const SizedBox(height: DwinoSpacing.xs),
          Text(p.question!),
          const SizedBox(height: DwinoSpacing.md),
          Text(g.tutorAnswerTitle, style: theme.textTheme.labelLarge),
          const SizedBox(height: DwinoSpacing.xs),
          Text(p.tutorAnswer!, style: context.tokens.emphasis),
          const SizedBox(height: DwinoSpacing.lg),
          Text(g.judgePrompt, style: theme.textTheme.labelLarge),
          const SizedBox(height: DwinoSpacing.sm),
          OptionCard(
            title: g.isTrue,
            description: '',
            selected: _judgement == true,
            onTap: () => setState(() => _judgement = true),
          ),
          const SizedBox(height: DwinoSpacing.sm),
          OptionCard(
            title: g.isFalse,
            description: '',
            selected: _judgement == false,
            onTap: () => setState(() => _judgement = false),
          ),
          if (_judgement == false) ...[
            const SizedBox(height: DwinoSpacing.md),
            TextField(
              controller: _reason,
              minLines: 1,
              maxLines: 4,
              maxLength: kGameMaxStudentChars,
              decoration: InputDecoration(labelText: g.reasonLabel),
            ),
            TextField(
              controller: _actual,
              minLines: 1,
              maxLines: 4,
              maxLength: kGameMaxStudentChars,
              decoration: InputDecoration(labelText: g.actualLabel),
            ),
          ],
          const SizedBox(height: DwinoSpacing.md),
          PrimaryButton(label: g.submit, onPressed: _judgement == null ? null : () => unawaited(_submitJudgement())),
        ],
      ),
    );
  }

  Widget _review(CompanionResult result, GameRound round) {
    final g = context.tr.companion.gameTool;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HauntingVerdict(tier: _hauntingState().tier),
        SectionCard(
          spookyIndex: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResultHeader(title: g.reviewTitle, result: result),
              const SizedBox(height: DwinoSpacing.sm),
              Text(g.reviewSummary(score: round.score), style: theme.textTheme.bodyLarge),
              const SizedBox(height: DwinoSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: SecondaryButton(
                  label: context.tr.companion.saved.back,
                  onPressed: () => setState(() => _viewing = null),
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < round.claims.length; i++) ...[
          const SizedBox(height: DwinoSpacing.md),
          _ClaimCard(claim: round.claims[i], number: i + 1),
        ],
      ],
    );
  }
}

/// A scored claim: what was asked, whether the Student was right, the truth, the points and the explanation.
class _ClaimCard extends StatelessWidget {
  final GameClaim claim;
  final int? number;
  const _ClaimCard({required this.claim, this.number});

  String _option(int? i) => i != null && i >= 0 && i < claim.options.length ? claim.options[i] : '';

  bool get _good => claim.outcome.isGood;

  @override
  Widget build(BuildContext context) {
    final g = context.tr.companion.gameTool;
    final o = g.outcome;
    final theme = Theme.of(context);
    final c = context.colors;
    final label = switch (claim.outcome) {
      ClaimOutcome.correctAnswer => o.correctAnswer,
      ClaimOutcome.wrongAnswer => o.wrongAnswer,
      ClaimOutcome.flaggedFalse => o.flaggedFalse,
      ClaimOutcome.flaggedFalseWithReason => o.flaggedFalseWithReason,
      ClaimOutcome.confirmedTrue => o.confirmedTrue,
      ClaimOutcome.wrongJudgement => o.wrongJudgement,
    };
    final points = g.points(points: claim.delta > 0 ? '+${claim.delta}' : '${claim.delta}');
    return SectionCard(
      spookyIndex: ((number ?? 0) + 2) % 8,
      child: Semantics(
        liveRegion: number == null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_good ? Symbols.check_circle : Symbols.cancel, color: _good ? c.successText : c.dangerText),
                const SizedBox(width: DwinoSpacing.sm),
                Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
                Text(points, style: theme.textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: DwinoSpacing.sm),
            Text(number == null ? claim.text : '$number. ${claim.text}', style: context.tokens.emphasisSmall),
            if (claim.tutorAnswer != null) ...[const SizedBox(height: DwinoSpacing.xs), Text(claim.tutorAnswer!)],
            const SizedBox(height: DwinoSpacing.xs),
            if (claim.type == GameQuestionType.multipleChoice) ...[
              if (!_good) Text(g.yourChoice(option: _option(claim.studentChoice))),
              Text(g.correctOption(option: _option(claim.correctIndex))),
            ] else
              Text(claim.truth == true ? g.wasTrue : g.wasFalse),
            if (claim.explanation.isNotEmpty) ...[
              const SizedBox(height: DwinoSpacing.xs),
              Text(g.explanation(text: claim.explanation), style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
