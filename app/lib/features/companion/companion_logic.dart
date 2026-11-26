// Pure rules of the Companion screens: translation languages, input checks, whether a run may start and the quiz
// session (Requirement 42). No widgets and no providers, so every rule is testable without a device.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/features/companion/companion_output.dart';
import 'package:dwino_ai/features/companion/companion_prompts.dart';
import 'package:dwino_ai/core/upload/upload_processor.dart';
import 'package:dwino_ai/core/upload/upload_types.dart';

/// A translation target. [promptName] is the English name the model reads; the screen shows the translated name
/// from `companion.languages.<code>`.
enum CompanionLanguage {
  en('English'),
  es('Spanish'),
  fr('French'),
  de('German'),
  it('Italian'),
  pt('Portuguese'),
  ru('Russian'),
  zh('Chinese'),
  ja('Japanese'),
  ko('Korean'),
  ar('Arabic'),
  hi('Hindi'),
  tr('Turkish'),
  sw('Swahili');

  final String promptName;
  const CompanionLanguage(this.promptName);

  /// The language stored as a preference. Falls back to [fallback] for an unknown or missing code.
  static CompanionLanguage fromCode(String? code, {CompanionLanguage fallback = CompanionLanguage.en}) {
    for (final l in values) {
      if (l.name == code) return l;
    }
    return fallback;
  }
}

/// The text a Student may give a tool, in characters. Longer text does not fit the on-device model.
const int kCompanionMaxInputChars = 20000;

/// A topic for a quiz is a short phrase.
const int kCompanionMaxTopicChars = 200;

/// The quiz length offered by default.
const int kQuizDefaultQuestions = 5;

/// What the Student gave a tool.
sealed class CompanionInput {
  const CompanionInput();
}

final class TextInput extends CompanionInput {
  final String text;

  /// The file the text came from, when it came from one.
  final String? fileName;
  const TextInput(this.text, {this.fileName});
}

final class ImageInput extends CompanionInput {
  final String fileName;
  final ImagePart image;
  const ImageInput(this.fileName, this.image);
}

/// Why an input cannot be used. The screen maps each to a message.
enum InputProblem {
  /// Nothing was entered.
  empty,

  /// More than [kCompanionMaxInputChars] characters.
  tooLong,

  /// A file type the tool does not read.
  unsupportedFile,

  /// A file over the upload limit (Requirement 28).
  fileTooLarge,

  /// An image, but the tool does not take one.
  imageNotAllowed,
}

class InputException implements Exception {
  final InputProblem problem;
  final String fileName;
  const InputException(this.problem, {this.fileName = ''});
}

/// The problem with typed or pasted [text], or null when it is usable.
InputProblem? textProblem(String text, {int maxChars = kCompanionMaxInputChars}) {
  final t = text.trim();
  if (t.isEmpty) return InputProblem.empty;
  if (t.length > maxChars) return InputProblem.tooLong;
  return null;
}

/// Reads one chosen file into an input. Text files become text. Images become an image input when
/// [allowImage] is true (Translate). The type is judged from the bytes, not the name (Requirement 28.5). Throws
/// [InputException].
Future<CompanionInput> readCompanionFile(
  String name,
  Uint8List bytes, {
  required int maxFileBytes,
  required bool allowImage,
  ImageResizer? resizer,
}) async {
  final processor = UploadProcessor(resizer: resizer, maxFileBytes: maxFileBytes);
  final UploadKind kind;
  try {
    kind = processor.validate(PickedUpload(name, bytes));
  } on UploadException catch (e) {
    throw InputException(switch (e.problem) {
      UploadProblem.tooLarge => InputProblem.fileTooLarge,
      UploadProblem.empty => InputProblem.empty,
      _ => InputProblem.unsupportedFile,
    }, fileName: name);
  }
  if (kind == UploadKind.text) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final problem = textProblem(text);
    if (problem != null) throw InputException(problem, fileName: name);
    return TextInput(text.trim(), fileName: name);
  }
  if (!kind.isImage) throw InputException(InputProblem.unsupportedFile, fileName: name);
  if (!allowImage) throw InputException(InputProblem.imageNotAllowed, fileName: name);
  // The on-device models read JPEG, PNG and WebP; HEIC is not read.
  if (kind == UploadKind.heic) throw InputException(InputProblem.unsupportedFile, fileName: name);
  try {
    final prepared = (await processor.prepare([PickedUpload(name, bytes)])).single;
    return ImageInput(name, prepared.part as ImagePart);
  } on UploadException catch (e) {
    throw InputException(
      e.problem == UploadProblem.tooLarge ? InputProblem.fileTooLarge : InputProblem.unsupportedFile,
      fileName: name,
    );
  }
}

/// Which route an image would take: the device reads it, or the cloud does (Apple devices and browsers without
/// the on-device model).
enum ImageRoute { onDevice, cloud }

ImageRoute imageRoute(HybridCapabilities capabilities) =>
    capabilities.supportsImage ? ImageRoute.onDevice : ImageRoute.cloud;

/// Whether a run may start now.
///
/// Cloud runs need a connection. A ready on-device model can answer without one when the Student prefers it and
/// the input is something it reads (an image only when [deviceReadsImages]).
bool canStartRun({
  required bool online,
  required bool deviceReady,
  required bool prefersDevice,
  required bool imageInput,
  required bool deviceReadsImages,
}) {
  if (online) return true;
  if (!deviceReady || !prefersDevice) return false;
  return !imageInput || deviceReadsImages;
}

/// The answers of one quiz and its score (Requirement 42.7). A question can be answered once.
class QuizSession {
  final List<QuizQuestion> questions;
  final List<int?> _answers;

  QuizSession(this.questions) : _answers = List<int?>.filled(questions.length, null);

  int get length => questions.length;

  /// The chosen option of question [i], or null when it is not answered.
  int? answerOf(int i) => _answers[i];

  bool isAnswered(int i) => _answers[i] != null;

  bool get complete => _answers.every((a) => a != null);

  /// Records the choice. Ignored when the question was answered already or [option] is not one of its options.
  void answer(int i, int option) {
    if (_answers[i] != null || option < 0 || option >= questions[i].options.length) return;
    _answers[i] = option;
  }

  bool isCorrect(int i) => _answers[i] == questions[i].answerIndex;

  int get score => [for (var i = 0; i < length; i++) if (isCorrect(i)) 1].length;
}

/// What the Student gives Quiz: a topic, text, or the summary of a past session.
enum QuizSource { topic, text, summary }

/// The material text of a quiz, or null when it is empty. A topic is turned into an instruction to write about it.
String quizMaterial(QuizSource source, String text) {
  final t = text.trim();
  if (t.isEmpty) return '';
  return source == QuizSource.topic ? 'Topic: $t' : t;
}

/// The tools of this screen family, by route name (`summarize`, `translate`, `quiz`).
CompanionTool? companionToolFromRoute(String name) => switch (name) {
  'summarize' => CompanionTool.summarize,
  'translate' => CompanionTool.translate,
  'quiz' => CompanionTool.quiz,
  _ => null,
};

/// Shown when a quiz has fewer valid questions than were asked for (invalid items are dropped).
bool quizShort(QuizOutput output, int asked) => output.questions.length < asked.clamp(kQuizMinQuestions, kQuizMaxQuestions);
