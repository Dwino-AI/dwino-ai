// Reads a Tutor reply into an ordered list of speech and actions (Requirement 24.1, 24.7, 24.13, 24.17,
// Property 16). Pure Dart.
import 'package:dwino_ai/core/ai/ai_types.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';

/// The exact reply by which the Tutor stays silent.
const String kIgnoreTurnSentinel = '<[IGNORE_TURN]>';

/// At most this many board actions of one reply are applied; later ones are dropped (Requirement 24.17).
const int kMaxBoardActionsPerReply = 50;

sealed class ReplyItem {
  const ReplyItem();
}

/// Text the Tutor speaks.
final class ReplySpeech extends ReplyItem {
  final String text;
  const ReplySpeech(this.text);
}

/// A decoded tool call. [call] is the original part, kept so the history can pair it with its response.
final class ReplyAction extends ReplyItem {
  final TutorAction action;
  final FunctionCallPart call;
  const ReplyAction(this.action, this.call);
}

/// A call that could not be used. It is not applied, but the model still gets a response for it.
final class RejectedCall {
  final FunctionCallPart call;

  /// A [ToolDecodeError] name, or `too_many_actions`.
  final String code;

  /// Which argument failed and how (no values), when known.
  final String? detail;
  const RejectedCall(this.call, this.code, [this.detail]);
}

sealed class ParsedReply {
  const ParsedReply();
}

/// The Tutor chose silence: nothing is spoken or drawn.
final class IgnoreReply extends ParsedReply {
  const IgnoreReply();
}

/// The sentinel came with other content. Nothing is spoken or drawn; the code is logged.
final class InvalidReply extends ParsedReply {
  final String code;
  const InvalidReply(this.code);
}

final class ItemsReply extends ParsedReply {
  final List<ReplyItem> items;
  final List<RejectedCall> rejected;
  const ItemsReply(this.items, this.rejected);

  bool get isEmpty => items.isEmpty;
}

abstract final class ReplyParser {
  /// Parses the parts of a model answer ([ModelResponse.parts]). Text parts that are only whitespace are dropped;
  /// other parts (media) are ignored.
  static ParsedReply parse(List<PromptPart> parts) {
    final texts = <String>[];
    final calls = <FunctionCallPart>[];
    for (final p in parts) {
      if (p is TextPart) texts.add(p.text);
      if (p is FunctionCallPart) calls.add(p);
    }
    final allText = texts.join();
    final hasSentinel = allText.contains(kIgnoreTurnSentinel);
    if (hasSentinel) {
      if (calls.isEmpty && allText.trim() == kIgnoreTurnSentinel) return const IgnoreReply();
      return const InvalidReply('ignore_sentinel_mixed');
    }

    final items = <ReplyItem>[];
    final rejected = <RejectedCall>[];
    var boardActions = 0;
    for (final p in parts) {
      switch (p) {
        case TextPart(:final text):
          final trimmed = text.trim();
          if (trimmed.isNotEmpty) items.add(ReplySpeech(trimmed));
        case FunctionCallPart(:final name, :final args):
          final decoded = decodeToolCall(name, args);
          final action = decoded.action;
          if (action == null) {
            rejected.add(RejectedCall(p, decoded.error!.name, decoded.detail));
          } else if (action is BoardAction && boardActions >= kMaxBoardActionsPerReply) {
            rejected.add(RejectedCall(p, 'too_many_actions'));
          } else {
            if (action is BoardAction) boardActions++;
            items.add(ReplyAction(action, p));
          }
        default:
          break;
      }
    }
    return ItemsReply(items, rejected);
  }
}
