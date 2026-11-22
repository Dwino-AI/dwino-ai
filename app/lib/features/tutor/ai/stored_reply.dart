// How a Tutor reply is stored in the `items` of a `tutor_reply` event (design "Session_Event documents"), and how it
// is read back into history parts. Pure Dart.
import 'package:dwino_ai/core/ai/ai_types.dart';

/// One stored item of a reply: spoken text, or a tool call with the response the app gave the model for it.
sealed class StoredReplyItem {
  const StoredReplyItem();

  Map<String, Object?> toJson();

  /// Reads a stored item; an item of an unknown shape gives null so it is skipped.
  static StoredReplyItem? fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'text':
        final text = json['text'];
        if (text is! String) return null;
        return StoredText(text, signature: json['sig'] as String?);
      case 'call':
        final name = json['name'];
        if (name is! String) return null;
        final args = json['args'];
        final response = json['response'];
        return StoredCall(
          name: name,
          args: args is Map ? Map<String, Object?>.from(args) : const {},
          response: response is Map ? Map<String, Object?>.from(response) : const {'ok': true},
          id: json['id'] as String?,
          signature: json['sig'] as String?,
        );
    }
    return null;
  }
}

final class StoredText extends StoredReplyItem {
  final String text;
  final String? signature;
  const StoredText(this.text, {this.signature});

  @override
  Map<String, Object?> toJson() => {'type': 'text', 'text': text, if (signature != null) 'sig': signature};
}

final class StoredCall extends StoredReplyItem {
  final String name;
  final Map<String, Object?> args;

  /// What the app answered the model for this call (`{ok: true}` or `{ok: false, error: code}`).
  final Map<String, Object?> response;
  final String? id;
  final String? signature;
  const StoredCall({required this.name, required this.args, required this.response, this.id, this.signature});

  @override
  Map<String, Object?> toJson() => {
    'type': 'call',
    'name': name,
    'args': args,
    'response': response,
    if (id != null) 'id': id,
    if (signature != null) 'sig': signature,
  };
}

/// The model turn and the function responses of a stored reply, ready for the history.
class ReplyHistory {
  /// The parts of the model turn: text and calls in order.
  final List<PromptPart> modelParts;

  /// One response per call, to lead the next user turn.
  final List<FunctionResponsePart> responses;
  const ReplyHistory(this.modelParts, this.responses);
}

ReplyHistory replyHistoryOf(Iterable<Map<String, Object?>> storedItems) {
  final model = <PromptPart>[];
  final responses = <FunctionResponsePart>[];
  for (final raw in storedItems) {
    final item = StoredReplyItem.fromJson(raw);
    switch (item) {
      case StoredText(:final text, :final signature):
        model.add(TextPart(text, signature: signature));
      case StoredCall(:final name, :final args, :final response, :final id, :final signature):
        model.add(FunctionCallPart(name, args, id: id, signature: signature));
        responses.add(FunctionResponsePart(name, response, id: id));
      case null:
        break;
    }
  }
  return ReplyHistory(model, responses);
}

/// The stored items of a reply, in the order the model produced them. [rejected] lists the calls that could not be
/// used; each gets `{ok: false, error: code}`. [results] overrides the function response of a call that was
/// applied (for example the failure message of a rejected memory edit); a call in neither gets `{ok: true}`.
///
/// Calls are matched by identity with the parts the parser saw.
List<StoredReplyItem> storedItemsOf(
  List<PromptPart> parts, {
  List<({FunctionCallPart call, String code})> rejected = const [],
  Map<FunctionCallPart, Map<String, Object?>> results = const {},
}) {
  final out = <StoredReplyItem>[];
  for (final p in parts) {
    switch (p) {
      case TextPart(:final text, :final signature):
        final trimmed = text.trim();
        if (trimmed.isNotEmpty) out.add(StoredText(trimmed, signature: signature));
      case FunctionCallPart(:final name, :final args, :final id, :final signature):
        final reject = rejected.where((r) => identical(r.call, p)).firstOrNull;
        out.add(
          StoredCall(
            name: name,
            args: args,
            response: reject != null ? {'ok': false, 'error': reject.code} : (results[p] ?? const {'ok': true}),
            id: id,
            signature: signature,
          ),
        );
      default:
        break;
    }
  }
  return out;
}
