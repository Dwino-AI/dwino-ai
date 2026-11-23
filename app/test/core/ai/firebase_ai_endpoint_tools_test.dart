// ignore_for_file: implementation_imports
import 'package:dwino_ai/core/ai/ai_types.dart' as ai;
import 'package:dwino_ai/core/ai/firebase_ai_endpoint.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_ai/src/content.dart' show parsePart;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('history parts keep thought signatures on the wire', () {
    const request = ai.AiRequest(
      role: ModelRole.tutorLlm,
      workspaceId: 'w',
      actorId: 'u',
      reason: LedgerReason.tutorTurn,
      turns: [
        ai.PromptTurn.model([
          ai.TextPart('Look here.', signature: 'sigA'),
          ai.FunctionCallPart('write_text', {'element_id': 'e1'}, id: 'c1', signature: 'sigB'),
          ai.FunctionCallPart('point_at', {'x': 1}),
        ]),
        ai.PromptTurn.user([
          ai.FunctionResponsePart('write_text', {'ok': true}, id: 'c1'),
        ]),
      ],
    );
    final wire = [for (final c in FirebaseAiEndpoint.contents(request)) c.toJson()];
    final modelParts = (wire[0] as Map)['parts'] as List;
    expect(modelParts[0], containsPair('text', 'Look here.'));
    expect(modelParts[0], containsPair('thoughtSignature', 'sigA'));
    expect((modelParts[1] as Map)['functionCall'], {
      'name': 'write_text',
      'args': {'element_id': 'e1'},
      'id': 'c1',
    });
    expect(modelParts[1], containsPair('thoughtSignature', 'sigB'));
    expect((modelParts[2] as Map).containsKey('thoughtSignature'), isFalse);
    expect((((wire[1] as Map)['parts'] as List)[0] as Map)['functionResponse'], containsPair('name', 'write_text'));
  });

  test('answer parts come back in order with signatures, without thought summaries', () {
    final response = GenerateContentResponse([
      Candidate(
        Content.model([
          parsePart({'text': 'thinking...', 'thought': true}),
          parsePart({'text': 'Hi', 'thoughtSignature': 's1'}),
          parsePart({
            'functionCall': {
              'name': 'draw_svg',
              'args': {'x': 3},
            },
            'thoughtSignature': 's2',
          }),
          const TextPart('bye'),
        ]),
        null,
        null,
        FinishReason.stop,
        null,
      ),
    ], null);
    final parts = FirebaseAiEndpoint.answerParts(response);
    expect(parts.length, 3);
    expect((parts[0] as ai.TextPart).signature, 's1');
    final call = parts[1] as ai.FunctionCallPart;
    expect(
      [call.name, call.args, call.signature],
      [
        'draw_svg',
        {'x': 3},
        's2',
      ],
    );
    expect((parts[2] as ai.TextPart).text, 'bye');
  });

  test('tool declarations become SDK schemas with the right required set', () {
    const tool = ai.ToolDeclaration(
      name: 'mark_landmarks',
      description: 'Marks landmarks',
      parameters: {
        'element_id': {'type': 'string'},
        'landmarks': {
          'type': 'array',
          'items': {
            'type': 'string',
            'enum': ['roots', 'maxima'],
          },
        },
        'size': {'type': 'number', 'minimum': 8, 'maximum': 96},
      },
      optional: ['size'],
    );
    final json = FirebaseAiEndpoint.declaration(tool).toJson();
    expect(json['name'], 'mark_landmarks');
    final schema = (json['parametersJsonSchema'] ?? json['parameters']) as Map;
    expect((schema['required'] as List).toSet(), {'element_id', 'landmarks'});
    expect(((schema['properties'] as Map)['landmarks'] as Map)['type'], 'array');
    expect(tool.toJson()['parameters'], containsPair('required', ['element_id', 'landmarks']));
  });
}
