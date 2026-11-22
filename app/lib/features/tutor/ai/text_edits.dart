// Tutor edits of the Session_Observation and the Student_Memory (Requirement 26.1 to 26.3, Property 21), on top of
// [applyNotebookEdits]. Pure Dart.
import 'package:dwino_ai/core/ai/text_edit.dart';

const int kMaxObservationChars = 1200;
const int kMaxMemoryChars = 2000;

/// The outcome of one edit call. On failure [text] is null and [error] is the message returned to the model
/// (it names the problem, for example a missing or repeated old_text, and never reaches the logs).
final class TutorEditResult {
  final String? text;
  final String? error;
  const TutorEditResult.ok(String this.text) : error = null;
  const TutorEditResult.failed(String this.error) : text = null;

  bool get ok => text != null;
}

abstract final class TutorTextEdits {
  /// Edits the Session_Observation: all edits apply or none do, then the result is clamped to two paragraphs and
  /// 1 200 characters.
  static TutorEditResult observation(String current, List<Edit> edits) {
    final edited = _apply(current, edits);
    if (!edited.ok) return edited;
    return TutorEditResult.ok(clampObservation(edited.text!));
  }

  /// Edits the Student_Memory. A result above 2 000 characters is rejected, never cut, so the model is asked for
  /// a shorter revision (Requirement 26.3).
  static TutorEditResult memory(String current, List<Edit> edits) {
    final edited = _apply(current, edits);
    if (!edited.ok) return edited;
    if (edited.text!.length > kMaxMemoryChars) {
      return TutorEditResult.failed(
        'The memory would be ${edited.text!.length} characters; the limit is $kMaxMemoryChars. Send a shorter '
        'revision that keeps only what matters most.',
      );
    }
    return edited;
  }

  static TutorEditResult _apply(String current, List<Edit> edits) {
    if (edits.isEmpty) return const TutorEditResult.failed('No edits given.');
    try {
      return TutorEditResult.ok(applyNotebookEdits(current, edits));
    } on Exception catch (e) {
      return TutorEditResult.failed(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// At most two paragraphs and 1 200 characters, cut at a word boundary when one is close.
  static String clampObservation(String text) {
    var out = clampToTwoParagraphs(text.trim());
    if (out.length > kMaxObservationChars) {
      final cut = out.substring(0, kMaxObservationChars);
      final space = cut.lastIndexOf(RegExp(r'\s'));
      out = (space > kMaxObservationChars * 0.8 ? cut.substring(0, space) : cut).trimRight();
    }
    return out;
  }
}
