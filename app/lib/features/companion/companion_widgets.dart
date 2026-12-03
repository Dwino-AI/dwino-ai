// Building blocks shared by the Summarize, Translate and Quiz screens (Requirement 42, 37).
import 'dart:async';
import 'dart:typed_data';

import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/design/spooky/haunting_logic.dart';
import 'package:dwino_ai/core/design/spooky/haunting_widgets.dart';
import 'package:dwino_ai/core/design/spooky/spooky_motion.dart'
    show spookyStill;
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart' show SpookyKind;
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/companion/companion_logic.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:dwino_ai/features/companion/study_context.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

/// The plain-language message of an input problem.
String inputProblemMessage(Translations t, InputException e) =>
    switch (e.problem) {
      InputProblem.empty =>
        e.fileName.isEmpty
            ? t.companion.input.empty
            : t.companion.input.emptyFile(name: e.fileName),
      InputProblem.tooLong => t.companion.input.tooLong(
        limit: kCompanionMaxInputChars,
      ),
      InputProblem.unsupportedFile => t.companion.input.unsupportedFile(
        name: e.fileName,
      ),
      InputProblem.fileTooLarge => t.companion.input.fileTooLarge(
        name: e.fileName,
      ),
      InputProblem.imageNotAllowed => t.companion.input.imageNotAllowed,
    };

/// The name of a translation language, in the language of the app.
String languageLabel(Translations t, CompanionLanguage l) {
  final x = t.companion.languages;
  return switch (l) {
    CompanionLanguage.en => x.en,
    CompanionLanguage.es => x.es,
    CompanionLanguage.fr => x.fr,
    CompanionLanguage.de => x.de,
    CompanionLanguage.it => x.it,
    CompanionLanguage.pt => x.pt,
    CompanionLanguage.ru => x.ru,
    CompanionLanguage.zh => x.zh,
    CompanionLanguage.ja => x.ja,
    CompanionLanguage.ko => x.ko,
    CompanionLanguage.ar => x.ar,
    CompanionLanguage.hi => x.hi,
    CompanionLanguage.tr => x.tr,
    CompanionLanguage.sw => x.sw,
  };
}

String toolLabel(Translations t, CompanionTool tool) => switch (tool) {
  CompanionTool.summarize => t.companion.summarize,
  CompanionTool.translate => t.companion.translate,
  CompanionTool.quiz => t.companion.quiz,
  CompanionTool.game => t.companion.game,
  CompanionTool.unknown => '',
};

/// Back button, title and one-sentence description at the top of a tool screen. The back button returns to the home
/// screen of the workspace, like the back button of a settings section.
class ToolHeader extends StatelessWidget {
  final String workspaceId;
  final String title;
  final String hint;
  const ToolHeader({
    super.key,
    required this.workspaceId,
    required this.title,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconAction(
          icon: Icons.arrow_back,
          tooltip: context.tr.nav.back,
          onPressed: () => context.go(AppPaths.home(workspaceId)),
        ),
        const SizedBox(width: DwinoSpacing.xs),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: DwinoSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: context.isSpooky
                      ? SpookyHeading(
                          title,
                          style: theme.textTheme.headlineSmall,
                        )
                      : Text(title, style: theme.textTheme.headlineSmall),
                ),
                const SizedBox(height: DwinoSpacing.xs),
                Text(hint, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Which class of model made a result, and which cloud model when it was the cloud (Requirement 31.10).
class ProducedByBadge extends StatelessWidget {
  final ProducedBy producedBy;
  final String? modelId;
  const ProducedByBadge({super.key, required this.producedBy, this.modelId});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion.result;
    final onDevice = producedBy == ProducedBy.onDevice;
    final label = onDevice
        ? t.onDevice
        : (modelId == null ? t.cloud : t.cloudModel(model: modelId!));
    return Chip(
      avatar: Icon(onDevice ? Symbols.smartphone : Symbols.cloud),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Header of a result: the producing model and, when the write is still queued, a note.
class ResultHeader extends StatelessWidget {
  final String title;
  final CompanionResult result;
  const ResultHeader({super.key, required this.title, required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleMedium),
              ),
            ),
            Flexible(
              child: ProducedByBadge(
                producedBy: result.producedBy,
                modelId: result.modelId,
              ),
            ),
          ],
        ),
        if (result.id.isEmpty) ...[
          const SizedBox(height: DwinoSpacing.xs),
          Text(
            context.tr.companion.result.savePending,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// A text field with a file button. A text file fills the field; an image (Translate) is shown as a chip.
class CompanionInputCard extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final int minLines;
  final int maxLength;
  final String? errorText;
  final bool enabled;
  final VoidCallback onChanged;

  /// Called when the Student chooses a file.
  final VoidCallback onChooseFile;
  final String chooseFileLabel;

  /// The chosen image, when the tool takes images. Replaces the text field.
  final ImageInput? image;
  final Uint8List? imagePreview;
  final VoidCallback? onRemoveImage;
  final String? imageNote;

  const CompanionInputCard({
    super.key,
    required this.controller,
    required this.label,
    required this.onChanged,
    required this.onChooseFile,
    required this.chooseFileLabel,
    this.minLines = 5,
    this.maxLength = kCompanionMaxInputChars,
    this.errorText,
    this.enabled = true,
    this.image,
    this.imagePreview,
    this.onRemoveImage,
    this.imageNote,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion.input;
    final c = context.colors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (image == null)
          TextField(
            controller: controller,
            enabled: enabled,
            minLines: minLines,
            maxLines: minLines + 8,
            maxLength: maxLength,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              labelText: label,
              alignLabelWithHint: true,
              errorText: errorText,
            ),
            onChanged: (_) => onChanged(),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(DwinoRadius.md),
              border: Border.all(color: c.hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(DwinoSpacing.md),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DwinoRadius.sm),
                    child: SizedBox.square(
                      dimension: DwinoLayout.minTarget * 2,
                      child: imagePreview == null
                          ? const Icon(Symbols.image)
                          : Image.memory(
                              imagePreview!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Symbols.image),
                            ),
                    ),
                  ),
                  const SizedBox(width: DwinoSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.fileChosen(name: image!.fileName),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (imageNote != null)
                          Text(imageNote!, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  IconAction(
                    icon: Symbols.close,
                    tooltip: t.removeFile(name: image!.fileName),
                    onPressed: enabled ? onRemoveImage : null,
                  ),
                ],
              ),
            ),
          ),
        if (image == null && imageNote != null) ...[
          const SizedBox(height: DwinoSpacing.xs),
          Text(imageNote!, style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: DwinoSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: SecondaryButton(
            label: chooseFileLabel,
            icon: Symbols.attach_file,
            onPressed: enabled ? onChooseFile : null,
          ),
        ),
      ],
    );
  }
}

/// The results stored earlier for [tool], newest first. They open from the local cache when offline (Requirement
/// 42.12).
class SavedResultsSection extends ConsumerWidget {
  final String workspaceId;
  final CompanionTool tool;
  final void Function(CompanionResult result) onOpen;
  const SavedResultsSection({
    super.key,
    required this.workspaceId,
    required this.tool,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.companion.saved;
    final results = ref.watch(companionResultsProvider(workspaceId, tool));
    final locale = Localizations.localeOf(context).toString();
    return SectionCard(
      spookyIndex: 2,
      title: t.title,
      child: results.when(
        loading: () => const SkeletonList(itemCount: 2),
        error: (_, _) => ErrorState(
          message: t.failed,
          onRetry: () =>
              ref.invalidate(companionResultsProvider(workspaceId, tool)),
        ),
        data: (items) => items.isEmpty
            ? Text(t.none)
            : Column(
                children: [
                  for (final r in items)
                    ListRow(
                      title: r.input.isEmpty
                          ? toolLabel(context.tr, tool)
                          : r.input,
                      subtitle: r.createdAt == null
                          ? null
                          : DateFormat.yMMMd(locale)
                                .add_Hm()
                                .format(r.createdAt!.toLocal()),
                      trailing: ProducedByBadge(
                        producedBy: r.producedBy,
                        modelId: r.modelId,
                      ),
                      onTap: () => onOpen(r),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Translation next to the source text (below it on narrow windows) (Requirement 42.6).
class TranslationView extends StatelessWidget {
  final String source;
  final String translation;
  final bool imageSource;
  const TranslationView({
    super.key,
    required this.source,
    required this.translation,
    this.imageSource = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion.translation;
    final theme = Theme.of(context);
    Widget pane(String title, String body) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.labelLarge),
        const SizedBox(height: DwinoSpacing.xs),
        SelectableText(body, style: theme.textTheme.bodyLarge),
      ],
    );
    final original = pane(
      imageSource ? t.imageSourceTitle : t.sourceTitle,
      source,
    );
    final translated = pane(t.resultTitle, translation);
    return WindowSizeBuilder(
      builder: (context, size) => size.isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                original,
                const SizedBox(height: DwinoSpacing.lg),
                translated,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: original),
                const SizedBox(width: DwinoSpacing.xl),
                Expanded(child: translated),
              ],
            ),
    );
  }
}

/// Answers one multiple-choice question at a time, then shows the score and a one-sentence explanation of each
/// question (Requirement 42.7).
class QuizPlayer extends StatefulWidget {
  final List<QuizQuestion> questions;
  final VoidCallback onNewQuiz;

  /// Receives the dread of the answers in the spooky style. A quiz gives no feedback while it is played, so the
  /// dread builds up answer by answer when the score is shown.
  final HauntingController? haunting;
  const QuizPlayer({
    super.key,
    required this.questions,
    required this.onNewQuiz,
    this.haunting,
  });

  @override
  State<QuizPlayer> createState() => _QuizPlayerState();
}

class _QuizPlayerState extends State<QuizPlayer> {
  late QuizSession _session = QuizSession(widget.questions);
  int _index = 0;
  bool _finished = false;
  Timer? _replay;

  @override
  void didUpdateWidget(QuizPlayer old) {
    super.didUpdateWidget(old);
    if (!identical(old.questions, widget.questions)) _restart();
  }

  @override
  void dispose() {
    _replay?.cancel();
    widget.haunting?.resetLater();
    super.dispose();
  }

  void _restart() {
    _replay?.cancel();
    widget.haunting?.set(HauntingState.idle);
    setState(() {
      _session = QuizSession(widget.questions);
      _index = 0;
      _finished = false;
    });
  }

  /// Plays the answers back one by one, so the dread rises and falls as it would have, then shows the results effect.
  void _haunt() {
    final haunting = widget.haunting;
    if (haunting == null) return;
    final trail = hauntingTrail([
      for (var i = 0; i < _session.length; i++) _session.isCorrect(i),
    ]);
    final done = HauntingState(dread: trail.last, finale: true);
    if (!context.isSpooky || spookyStill(context)) {
      haunting.set(done);
      return;
    }
    haunting.set(HauntingState(dread: trail.first));
    var step = 0;
    final interval = Duration(
      milliseconds: (4500 / _session.length).clamp(150, 450).round(),
    );
    _replay = Timer.periodic(interval, (timer) {
      step++;
      if (step < trail.length) {
        haunting.set(HauntingState(dread: trail[step]));
      } else {
        timer.cancel();
        haunting.set(done);
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      _finished ? _results(context) : _question(context);

  Widget _question(BuildContext context) {
    final t = context.tr.companion.quizTool;
    final theme = Theme.of(context);
    final q = _session.questions[_index];
    final chosen = _session.answerOf(_index);
    final last = _index == _session.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.questionOf(current: _index + 1, total: _session.length),
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: DwinoSpacing.sm),
        Text(q.question, style: context.tokens.emphasis),
        const SizedBox(height: DwinoSpacing.lg),
        for (var o = 0; o < q.options.length; o++) ...[
          OptionCard(
            title: q.options[o],
            description: '',
            longTitle: true,
            selected: chosen == o,
            onTap: () => setState(() => _session.answer(_index, o)),
          ),
          const SizedBox(height: DwinoSpacing.sm),
        ],
        const SizedBox(height: DwinoSpacing.sm),
        PrimaryButton(
          label: last ? t.finish : t.next,
          onPressed: chosen == null
              ? null
              : () => setState(() {
                  if (last) {
                    _finished = true;
                    _haunt();
                  } else {
                    _index++;
                  }
                }),
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final t = context.tr.companion.quizTool;
    final theme = Theme.of(context);
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            t.score(score: _session.score, total: _session.length),
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        if (widget.haunting case final haunting?)
          ValueListenableBuilder<HauntingState>(
            valueListenable: haunting,
            builder: (context, state, _) => state.finale
                ? Padding(
                    padding: const EdgeInsets.only(bottom: DwinoSpacing.md),
                    child: HauntingVerdict(tier: state.tier),
                  )
                : const SizedBox.shrink(),
          ),
        for (var i = 0; i < _session.length; i++) ...[
          _ReviewCard(
            number: i + 1,
            question: _session.questions[i],
            chosen: _session.answerOf(i),
            correct: _session.isCorrect(i),
            colors: c,
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        Wrap(
          spacing: DwinoSpacing.md,
          runSpacing: DwinoSpacing.sm,
          children: [
            PrimaryButton(label: t.again, onPressed: widget.onNewQuiz),
            SecondaryButton(label: t.restart, onPressed: _restart),
          ],
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final int number;
  final QuizQuestion question;
  final int? chosen;
  final bool correct;
  final DwinoColors colors;
  const _ReviewCard({
    required this.number,
    required this.question,
    required this.chosen,
    required this.correct,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion.quizTool;
    final theme = Theme.of(context);
    return SectionCard(
      spookyIndex: number % 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correct ? Symbols.check_circle : Symbols.cancel,
                color: correct ? colors.successText : colors.dangerText,
              ),
              const SizedBox(width: DwinoSpacing.sm),
              Text(
                correct ? t.correct : t.wrong,
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          const SizedBox(height: DwinoSpacing.sm),
          Text(
            '$number. ${question.question}',
            style: context.tokens.emphasisSmall,
          ),
          const SizedBox(height: DwinoSpacing.sm),
          if (!correct && chosen != null)
            Text('${t.yourAnswer}: ${question.options[chosen!]}'),
          Text('${t.correctAnswer}: ${question.options[question.answerIndex]}'),
          if (question.explanation.isNotEmpty) ...[
            const SizedBox(height: DwinoSpacing.xs),
            Text(
              t.explanation(text: question.explanation),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// A row of tool entries for the home screen.
class CompanionToolsBar extends StatelessWidget {
  final void Function(CompanionTool tool) onOpen;
  const CompanionToolsBar({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion;
    final spooky = context.isSpooky;
    final title = Text(
      t.toolsTitle,
      style: Theme.of(context).textTheme.titleSmall,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: spooky ? SpookyHeading(t.toolsTitle) : title,
        ),
        SizedBox(height: spooky ? DwinoSpacing.md : DwinoSpacing.sm),
        Wrap(
          spacing: spooky ? DwinoSpacing.md : DwinoSpacing.sm,
          runSpacing: spooky ? DwinoSpacing.md : DwinoSpacing.sm,
          children: [
            for (final (i, (tool, icon, kind, spookyIcon)) in [
              (
                CompanionTool.quiz,
                Symbols.quiz,
                SpookyKind.ghost,
                Symbols.question_mark,
              ),
              (
                CompanionTool.game,
                Symbols.rule,
                SpookyKind.coffin,
                Symbols.skull,
              ),
              (
                CompanionTool.summarize,
                Symbols.notes,
                SpookyKind.pumpkin,
                Symbols.candle,
              ),
              (
                CompanionTool.translate,
                Symbols.translate,
                SpookyKind.bat,
                Symbols.translate,
              ),
            ].indexed)
              if (spooky)
                SpookyToolChip(
                  kind: kind,
                  icon: spookyIcon,
                  label: toolLabel(context.tr, tool),
                  index: i,
                  onTap: () => onOpen(tool),
                )
              else
                ActionChip(
                  avatar: Icon(icon),
                  label: Text(toolLabel(context.tr, tool)),
                  onPressed: () => onOpen(tool),
                  backgroundColor: context.colors.surfaceRaised,
                ),
          ],
        ),
      ],
    );
  }
}

/// Quiz source choice.
SegmentedChoice<QuizSource> quizSourceChoice(
  BuildContext context, {
  required QuizSource value,
  required ValueChanged<QuizSource> onChanged,
}) {
  final t = context.tr.companion.quizTool;
  return SegmentedChoice<QuizSource>(
    options: [
      ChoiceOption(value: QuizSource.topic, label: t.sourceTopic),
      ChoiceOption(value: QuizSource.text, label: t.sourceText),
      ChoiceOption(value: QuizSource.summary, label: t.sourceSummary),
    ],
    value: value,
    onChanged: onChanged,
  );
}

/// The line "Using your recent sessions as context: titles" with its switch, or the no-context message when the switch
/// is off or no session is processed (Requirement 42.14, 42.15). [enabled] is the switch of this screen visit.
class StudyContextLine extends ConsumerWidget {
  final String workspaceId;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  const StudyContextLine({
    super.key,
    required this.workspaceId,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.companion.studyContext;
    final recent = ref.watch(recentStudyContextProvider(workspaceId));
    final StudyContext data = recent.value ?? StudyContext.none;
    if (recent.isLoading && !recent.hasValue)
      return const LinearProgressIndicator();
    if (data.isEmpty) {
      return StatusBanner(message: '${t.none} ${t.hint}');
    }
    return SectionCard(
      spookyIndex: 2,
      child: SwitchListTile(
        title: Text(enabled ? t.using(titles: data.titles.join(', ')) : t.none),
        subtitle: enabled ? null : Text(t.hint),
        value: enabled,
        onChanged: onChanged,
      ),
    );
  }
}
