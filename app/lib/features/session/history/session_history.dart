// What the session history shows, read from the metadata events of a Tutor_Session (Requirement 54). Pure Dart.
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/features/tutor/ai/stored_reply.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';

sealed class HistoryEntry {
  /// Sequence number of the event the entry comes from. A Student entry's turn video is stored under it.
  final int seq;
  const HistoryEntry(this.seq);
}

final class StudentHistoryEntry extends HistoryEntry {
  final String? transcript;
  final TranscriptStatus transcriptStatus;
  final bool hasSpeech;
  final int durationMs;
  final List<UploadInfo> uploads;
  const StudentHistoryEntry({
    required int seq,
    required this.transcript,
    required this.transcriptStatus,
    required this.hasSpeech,
    required this.durationMs,
    required this.uploads,
  }) : super(seq);
}

final class TutorHistoryEntry extends HistoryEntry {
  /// Text and board actions in the order the Tutor produced them.
  final List<HistoryPart> parts;
  const TutorHistoryEntry({required int seq, required this.parts}) : super(seq);
}

sealed class HistoryPart {
  const HistoryPart();
}

final class HistoryText extends HistoryPart {
  final String text;
  const HistoryText(this.text);
}

/// One board action. [action] is null when its stored arguments can no longer be decoded.
final class HistoryAction extends HistoryPart {
  final String name;
  final TutorAction? action;

  /// The app rejected the call when the reply played (or it cannot be decoded now).
  final bool failed;
  const HistoryAction({required this.name, required this.action, required this.failed});

  String? get speech => switch (action) {
    BoardAction(:final speech) => speech,
    _ => null,
  };
}

/// Calls that do not act on the board, left out of the history.
const Set<String> kOffBoardTools = {
  ToolNames.updateSessionObservation,
  ToolNames.updateMemory,
  ToolNames.searchSessionObservations,
  ToolNames.resumeExplanation,
};

/// The history entries of [events], in sequence order. Other kinds of events are ignored, and a reply with nothing
/// to show (for example one that only took notes) gives no entry.
List<HistoryEntry> historyOf(Iterable<SessionEvent> events) {
  final sorted = events.toList()..sort((a, b) => a.seq.compareTo(b.seq));
  final out = <HistoryEntry>[];
  for (final e in sorted) {
    switch (e.payload) {
      case StudentTurnPayload(
        :final transcript,
        :final transcriptStatus,
        :final hasSpeech,
        :final durationMs,
        :final uploads,
      ):
        out.add(
          StudentHistoryEntry(
            seq: e.seq,
            transcript: transcript?.trim().isEmpty ?? true ? null : transcript!.trim(),
            transcriptStatus: transcriptStatus,
            hasSpeech: hasSpeech,
            durationMs: durationMs,
            uploads: uploads,
          ),
        );
      case TutorReplyPayload(:final items):
        final parts = <HistoryPart>[];
        for (final raw in items) {
          switch (StoredReplyItem.fromJson(raw)) {
            case StoredText(:final text) when text.trim().isNotEmpty:
              parts.add(HistoryText(text.trim()));
            case StoredCall(:final name, :final args, :final response) when !kOffBoardTools.contains(name):
              final decoded = decodeToolCall(name, args);
              parts.add(
                HistoryAction(
                  name: name,
                  action: decoded.action,
                  failed: decoded.action == null || response['ok'] == false,
                ),
              );
            default:
              break;
          }
        }
        if (parts.isNotEmpty) out.add(TutorHistoryEntry(seq: e.seq, parts: parts));
      default:
        break;
    }
  }
  return out;
}
