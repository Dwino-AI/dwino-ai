import 'dart:convert';

/// The single prompt of a hybrid call: the on-device models take one prompt and the SDK hybrid modes take no
/// runtime schema, so the system instruction and the response schema are written into the text (design A5, A7).
String hybridPrompt(String prompt, {String? systemInstruction, Map<String, Object?>? responseSchema}) {
  final out = StringBuffer();
  if (systemInstruction != null && systemInstruction.trim().isNotEmpty) {
    out
      ..write(systemInstruction.trim())
      ..write('\n\n');
  }
  out.write(prompt);
  if (responseSchema != null) {
    out
      ..write('\n\nReply with only a JSON object that matches this JSON schema, with no other text:\n')
      ..write(jsonEncode(responseSchema));
  }
  return out.toString();
}
