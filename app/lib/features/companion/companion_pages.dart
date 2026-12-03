// The Summarize, Translate and Quiz screens (Requirement 42, 37). Routes: /w/:workspaceId/tools/:tool.
//
// Each screen takes the input, runs the tool through `CompanionController` and shows the result with the model that
// made it. Runs that need the cloud are disabled while the device is offline; stored results stay open.
import 'dart:async';

import 'package:dwino_ai/core/data/models/content_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/design/spooky/haunting_logic.dart';
import 'package:dwino_ai/core/design/spooky/haunting_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/model_variant_label.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/companion/companion_controller.dart';
import 'package:dwino_ai/features/companion/companion_logic.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart';
import 'package:dwino_ai/features/companion/companion_providers.dart';
import 'package:dwino_ai/features/companion/companion_widgets.dart';
import 'package:dwino_ai/features/companion/game/game_page.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/widgets/confirm_cost.dart';
import 'package:dwino_ai/core/sessions/session_providers.dart' show pastSummaryProvider;
import 'package:dwino_ai/core/widgets/session_picker.dart';
import 'package:dwino_ai/features/companion/study_context.dart';
import 'package:dwino_ai/core/upload/ui_image_resizer.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Extensions the file button offers. The content is checked again from its bytes.
const List<String> kTextFileExtensions = ['txt'];
const List<String> kImageFileExtensions = ['png', 'jpg', 'jpeg', 'webp'];

Flag _flagOf(CompanionTool tool) => switch (tool) {
  CompanionTool.summarize => Flag.summarize,
  CompanionTool.translate => Flag.translate,
  CompanionTool.quiz => Flag.quiz,
  CompanionTool.game || CompanionTool.unknown => Flag.game,
};

/// The screen of one tool, or the "turned off" state while its kill switch is off.
class CompanionToolPage extends ConsumerWidget {
  final String workspaceId;
  final CompanionTool tool;
  const CompanionToolPage({super.key, required this.workspaceId, required this.tool});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(flagEnabledProvider(_flagOf(tool)))) {
      return EmptyState(icon: Icons.block, message: context.tr.companion.unavailableTitle);
    }
    return switch (tool) {
      CompanionTool.summarize => SummarizePage(workspaceId: workspaceId),
      CompanionTool.translate => TranslatePage(workspaceId: workspaceId),
      CompanionTool.quiz => QuizPage(workspaceId: workspaceId),
      CompanionTool.game => GamePage(workspaceId: workspaceId),
      CompanionTool.unknown => const SizedBox.shrink(),
    };
  }
}

/// What a screen shows below its input: one result, fresh or stored.
class _Shown {
  final CompanionResult result;
  final CompanionOutput output;

  /// The source text of a fresh run; a stored result only has the short description in [CompanionResult.input].
  final String? source;
  final bool imageSource;

  /// How many questions a fresh quiz asked for, to tell the Student when some were dropped.
  final int? asked;
  const _Shown(this.result, this.output, {this.source, this.imageSource = false, this.asked});
}

/// Shared behaviour of the three screens: running a spec, the busy and error state and opening stored results.
abstract class _ToolState<W extends ConsumerStatefulWidget> extends ConsumerState<W> {
  String get workspaceId;
  CompanionTool get tool;

  bool running = false;
  String? error;
  _Shown? shown;

  /// A bumped value restarts the quiz player when a new quiz replaces the shown one.
  int generation = 0;

  Future<void> run(CompanionSpec spec, _Shown Function(CompanionCompleted done) toShown) async {
    final t = context.tr;
    setState(() {
      running = true;
      error = null;
    });
    final outcome = await ref
        .read(companionControllerProvider)
        .run(
          spec,
          workspaceId: workspaceId,
          confirm: (cost) => mounted ? confirmCost(context, cost) : Future.value(false),
        );
    if (!mounted) return;
    setState(() {
      running = false;
      switch (outcome) {
        case CompanionCompleted():
          shown = toShown(outcome);
          generation++;
        case CompanionFailed(:final error):
          this.error = error.message(t);
        case CompanionDeclined():
          break;
      }
    });
    if (outcome is CompanionCompleted) ref.invalidate(companionResultsProvider(workspaceId, tool));
  }

  void open(CompanionResult result) {
    final output = ref.read(companionControllerProvider).decode(result);
    setState(() {
      error = output == null ? context.tr.companion.saved.unreadable : null;
      if (output != null) {
        shown = _Shown(result, output);
        generation++;
      }
    });
  }

  /// Picks a file and returns its input, or null when nothing was chosen or the file cannot be used.
  Future<CompanionInput?> pickFile({required bool allowImage}) async {
    final t = context.tr;
    final maxBytes = ref.read(limitsConfigProvider).uploadMaxBytes;
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [...kTextFileExtensions, if (allowImage) ...kImageFileExtensions],
      );
      if (files.isEmpty) return null;
      final bytes = await files.first.readAsBytes();
      final input = await readCompanionFile(
        files.first.name,
        bytes,
        maxFileBytes: maxBytes,
        allowImage: allowImage,
        resizer: const UiImageResizer(),
      );
      if (mounted) setState(() => error = null);
      return input;
    } on InputException catch (e) {
      if (mounted) setState(() => error = inputProblemMessage(t, e));
    } on Object {
      if (mounted) setState(() => error = t.companion.input.readFailed);
    }
    return null;
  }

  /// Wraps the whole screen. The Quiz screen haunts it in the spooky style.
  Widget frame(Widget body) => body;

  /// The banners and the stored results that every screen shows around its own input.
  Widget layout({
    required String title,
    required String hint,
    required List<Widget> input,
    required Widget runButton,
    required CompanionRunGate gate,
    required bool needsCloud,
    required Widget? result,
  }) {
    final t = context.tr.companion;
    return frame(
      ContentFrame(
        // A scroll view with a column, not a lazy list: every section stays built, so nothing is rebuilt or changes
        // height while scrolling.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DwinoSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ToolHeader(workspaceId: workspaceId, title: title, hint: hint),
              const SizedBox(height: DwinoSpacing.lg),
              if (!gate.online) ...[
                StatusBanner(
                  kind: StatusKind.warning,
                  message: needsCloud ? t.offlineCloud : context.tr.common.offline,
                ),
                const SizedBox(height: DwinoSpacing.lg),
              ],
              ...input,
              const SizedBox(height: DwinoSpacing.lg),
              if (result == null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ModelVariantLabel(variant: gate.expectedVariant, subject: context.tr.modelVariant.expected),
                ),
                const SizedBox(height: DwinoSpacing.sm),
              ],
              runButton,
              if (error != null) ...[
                const SizedBox(height: DwinoSpacing.lg),
                StatusBanner(kind: StatusKind.danger, message: error!, onDismiss: () => setState(() => error = null)),
              ],
              if (result != null) ...[const SizedBox(height: DwinoSpacing.xl), result],
              const SizedBox(height: DwinoSpacing.xl),
              SavedResultsSection(workspaceId: workspaceId, tool: tool, onOpen: open),
            ],
          ),
        ),
      ),
    );
  }

  Widget resultCard(String title, Widget body) {
    final s = shown!;
    return SectionCard(
      spookyIndex: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResultHeader(title: title, result: s.result),
          const SizedBox(height: DwinoSpacing.md),
          body,
        ],
      ),
    );
  }
}

// ---- Summarize ----

class SummarizePage extends ConsumerStatefulWidget {
  final String workspaceId;
  const SummarizePage({super.key, required this.workspaceId});

  @override
  ConsumerState<SummarizePage> createState() => _SummarizePageState();
}

class _SummarizePageState extends _ToolState<SummarizePage> {
  final _text = TextEditingController();
  String? _problem;

  @override
  String get workspaceId => widget.workspaceId;
  @override
  CompanionTool get tool => CompanionTool.summarize;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final input = await pickFile(allowImage: false);
    if (input is TextInput && mounted) {
      setState(() {
        _text.text = input.text;
        _problem = null;
      });
    }
  }

  Future<void> _summarize() async {
    final problem = textProblem(_text.text);
    if (problem != null) {
      setState(() => _problem = inputProblemMessage(context.tr, InputException(problem)));
      return;
    }
    setState(() => _problem = null);
    final text = _text.text;
    await run(CompanionSpec.summarize(text), (done) => _Shown(done.result, done.output, source: text));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion;
    final gate = ref.watch(companionRunGateProvider);
    final s = shown;
    return layout(
      title: t.summarize,
      hint: t.summarizeHint,
      gate: gate,
      needsCloud: true,
      input: [
        CompanionInputCard(
          controller: _text,
          label: t.input.textLabel,
          errorText: _problem,
          enabled: !running,
          onChanged: () => setState(() => _problem = null),
          onChooseFile: _choose,
          chooseFileLabel: t.input.chooseFileText,
        ),
      ],
      runButton: PrimaryButton(
        label: t.summary.run,
        loading: running,
        onPressed: gate.canStart(imageInput: false) ? _summarize : null,
      ),
      result: s?.output is SummaryOutput
          ? resultCard(
              t.summary.resultTitle,
              SelectableText((s!.output as SummaryOutput).summary, style: Theme.of(context).textTheme.bodyLarge),
            )
          : null,
    );
  }
}

// ---- Translate ----

class TranslatePage extends ConsumerStatefulWidget {
  final String workspaceId;
  const TranslatePage({super.key, required this.workspaceId});

  @override
  ConsumerState<TranslatePage> createState() => _TranslatePageState();
}

class _TranslatePageState extends _ToolState<TranslatePage> {
  final _text = TextEditingController();
  ImageInput? _image;
  String? _problem;

  @override
  String get workspaceId => widget.workspaceId;
  @override
  CompanionTool get tool => CompanionTool.translate;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final input = await pickFile(allowImage: true);
    if (!mounted) return;
    switch (input) {
      case TextInput(:final text):
        setState(() {
          _text.text = text;
          _image = null;
          _problem = null;
        });
      case ImageInput():
        setState(() {
          _image = input;
          _problem = null;
        });
      case null:
        break;
    }
  }

  Future<void> _translate(CompanionLanguage language) async {
    final image = _image;
    if (image != null) {
      await run(
        CompanionSpec.translateImage(image.image, imageName: image.fileName, targetLanguage: language.promptName),
        (done) => _Shown(done.result, done.output, source: image.fileName, imageSource: true),
      );
      return;
    }
    final problem = textProblem(_text.text);
    if (problem != null) {
      setState(() => _problem = inputProblemMessage(context.tr, InputException(problem)));
      return;
    }
    setState(() => _problem = null);
    final text = _text.text;
    await run(
      CompanionSpec.translate(text, targetLanguage: language.promptName),
      (done) => _Shown(done.result, done.output, source: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.companion;
    final gate = ref.watch(companionRunGateProvider);
    final language = ref.watch(translateTargetProvider);
    final s = shown;
    final image = _image;
    return layout(
      title: t.translate,
      hint: t.translateHint,
      gate: gate,
      needsCloud: true,
      input: [
        DropdownMenu<CompanionLanguage>(
          key: ValueKey(language),
          initialSelection: language,
          label: Text(t.translation.targetLabel),
          expandedInsets: EdgeInsets.zero,
          enabled: !running,
          requestFocusOnTap: false,
          dropdownMenuEntries: [
            for (final l in CompanionLanguage.values) DropdownMenuEntry(value: l, label: languageLabel(context.tr, l)),
          ],
          onSelected: (l) {
            if (l != null) unawaited(ref.read(translateTargetProvider.notifier).set(l));
          },
        ),
        const SizedBox(height: DwinoSpacing.lg),
        CompanionInputCard(
          controller: _text,
          label: t.input.textLabel,
          errorText: _problem,
          enabled: !running,
          onChanged: () => setState(() => _problem = null),
          onChooseFile: _choose,
          chooseFileLabel: t.input.chooseFile,
          image: image,
          imagePreview: image?.image.bytes,
          onRemoveImage: () => setState(() => _image = null),
          imageNote: gate.imageRouteOf == ImageRoute.onDevice ? t.translation.imageOnDevice : t.translation.imageCloud,
        ),
      ],
      runButton: PrimaryButton(
        label: t.translation.run,
        loading: running,
        onPressed: gate.canStart(imageInput: image != null) ? () => _translate(language) : null,
      ),
      result: s?.output is TranslationOutput
          ? resultCard(
              t.translation.resultTitle,
              TranslationView(
                source: s!.source ?? s.result.input,
                translation: (s.output as TranslationOutput).translation,
                imageSource: s.imageSource,
              ),
            )
          : null,
    );
  }
}

// ---- Quiz ----

class QuizPage extends ConsumerStatefulWidget {
  final String workspaceId;
  const QuizPage({super.key, required this.workspaceId});

  @override
  ConsumerState<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends _ToolState<QuizPage> {
  final _text = TextEditingController();
  QuizSource _source = QuizSource.topic;
  int _count = kQuizDefaultQuestions;
  String? _sessionId;
  String? _problem;

  /// The switch of the recent study context. It applies to this visit only (Requirement 42.15).
  bool _useContext = true;

  @override
  String get workspaceId => widget.workspaceId;
  @override
  CompanionTool get tool => CompanionTool.quiz;

  /// What the answered quiz does to the spooky style (see [HauntingStage]).
  final _haunting = HauntingController();

  @override
  void dispose() {
    _text.dispose();
    _haunting.dispose();
    super.dispose();
  }

  @override
  Widget frame(Widget body) => ValueListenableBuilder<HauntingState>(
    valueListenable: _haunting,
    child: body,
    builder: (context, state, child) => HauntingStage(state: state, child: child!),
  );

  Future<void> _choose() async {
    final input = await pickFile(allowImage: false);
    if (input is TextInput && mounted) {
      setState(() {
        _text.text = input.text;
        _problem = null;
      });
    }
  }

  Future<void> _make() async {
    final String material;
    StudyContext? studyContext;
    if (_source == QuizSource.summary) {
      final id = _sessionId;
      final summary = id == null ? null : ref.read(pastSummaryProvider(id)).value;
      if (summary == null) return;
      material = [summary.text, ...summary.highlights].join('\n');
    } else {
      final limit = _source == QuizSource.topic ? kCompanionMaxTopicChars : kCompanionMaxInputChars;
      if (_source == QuizSource.topic && _useContext) {
        // Only the topic source gets the recent study context (Requirement 42.14, 42.15).
        studyContext = await _readContext();
        if (!mounted) return;
      }
      final typedNothing = _text.text.trim().isEmpty;
      final problem = _source == QuizSource.topic && typedNothing && studyContext != null
          ? null
          : textProblem(_text.text, maxChars: limit);
      if (problem != null) {
        setState(() => _problem = inputProblemMessage(context.tr, InputException(problem)));
        return;
      }
      material = quizMaterial(_source, _text.text);
    }
    setState(() => _problem = null);
    final asked = _count;
    await run(
      CompanionSpec.quiz(material, count: asked, studyContext: studyContext),
      (done) => _Shown(done.result, done.output, asked: asked),
    );
  }

  /// The recent study context, or null when there is none or it cannot be read.
  Future<StudyContext?> _readContext() async {
    try {
      final c = await ref.read(recentStudyContextProvider(workspaceId).future);
      return c.isEmpty ? null : c;
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    final t = tr.companion;
    final gate = ref.watch(companionRunGateProvider);
    final s = shown;
    final summary = _sessionId == null ? null : ref.watch(pastSummaryProvider(_sessionId!)).value;
    final ready = _source != QuizSource.summary || summary != null;
    final output = s?.output;
    return layout(
      title: t.quiz,
      hint: t.quizHint,
      gate: gate,
      needsCloud: true,
      input: [
        Text(t.quizTool.sourceLabel, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: DwinoSpacing.sm),
        quizSourceChoice(
          context,
          value: _source,
          onChanged: (v) => setState(() {
            _source = v;
            _problem = null;
          }),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        if (_source == QuizSource.summary)
          ProcessedSessionPicker(
            workspaceId: workspaceId,
            selectedId: _sessionId,
            enabled: !running,
            onChanged: (v) => setState(() => _sessionId = v),
          )
        else ...[
          CompanionInputCard(
            controller: _text,
            label: _source == QuizSource.topic ? t.quizTool.topicLabel : t.input.textLabel,
            minLines: _source == QuizSource.topic ? 1 : 5,
            maxLength: _source == QuizSource.topic ? kCompanionMaxTopicChars : kCompanionMaxInputChars,
            errorText: _problem,
            enabled: !running,
            onChanged: () => setState(() => _problem = null),
            onChooseFile: _choose,
            chooseFileLabel: t.input.chooseFileText,
          ),
          if (_source == QuizSource.topic) ...[
            const SizedBox(height: DwinoSpacing.md),
            StudyContextLine(
              workspaceId: workspaceId,
              enabled: _useContext,
              onChanged: (v) => setState(() => _useContext = v),
            ),
          ],
        ],
        const SizedBox(height: DwinoSpacing.lg),
        Text(t.quizTool.countLabel(count: _count), style: Theme.of(context).textTheme.labelLarge),
        Slider(
          value: _count.toDouble(),
          min: kQuizMinQuestions.toDouble(),
          max: kQuizMaxQuestions.toDouble(),
          divisions: kQuizMaxQuestions - kQuizMinQuestions,
          label: '$_count',
          semanticFormatterCallback: (v) => t.quizTool.countLabel(count: v.round()),
          onChanged: running ? null : (v) => setState(() => _count = v.round()),
        ),
      ],
      runButton: PrimaryButton(
        label: t.quizTool.run,
        loading: running,
        onPressed: ready && gate.canStart(imageInput: false) ? _make : null,
      ),
      result: output is QuizOutput
          ? resultCard(
              t.quiz,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s!.asked != null && quizShort(output, s.asked!)) ...[
                    StatusBanner(
                      message: t.quizTool.shortQuiz(valid: output.questions.length, asked: s.asked!),
                    ),
                    const SizedBox(height: DwinoSpacing.md),
                  ],
                  QuizPlayer(
                    key: ValueKey(generation),
                    questions: output.questions,
                    haunting: _haunting,
                    onNewQuiz: () => setState(() => shown = null),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}
