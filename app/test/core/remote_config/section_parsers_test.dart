import 'dart:convert';
import 'dart:io';

import 'package:dwino_ai/core/remote_config/config_types.dart';
import 'package:dwino_ai/core/remote_config/default_config.dart';
import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:dwino_ai/core/remote_config/section_parsers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

import '../../helpers/config_fixtures.dart';

// Parsers by Remote_Config parameter name, for the shared test vectors.
final Map<String, SectionOutcome<Object?> Function(String raw)> _parsers = {
  'cfg_models': (raw) => parseSection(raw, parseModels),
  'cfg_pricing': (raw) => parseSection(raw, parsePricing),
  'cfg_credits': (raw) => parseSection(raw, parseCredits),
  'cfg_limits': (raw) => parseSection(raw, parseLimits),
  'cfg_thresholds': (raw) => parseSection(raw, parseThresholds),
  'cfg_flags': (raw) => parseSection(raw, (j) => parseFlags(j, defaults: const {})),
  'cfg_app': (raw) => parseSection(raw, parseApp),
  'cfg_consent': (raw) => parseSection(raw, parseConsent),
  'cfg_browser_support': (raw) => parseSection(raw, parseBrowserSupport),
};

/// Vectors that the JSON Schema accepts but the validators reject, because the rule spans several fields.
const _semantic = {
  'models: fallback cycle',
  'credits: threshold above max reservation',
  'app: recommended below minimum',
  'app: duplicate model ids',
  'consent: consent age below minimum age',
  'pricing: bad date',
};

void main() {
  final vectors = (jsonDecode(File('../shared/remote-config/vectors.json').readAsStringSync()) as List)
      .cast<Map<String, Object?>>();
  final schemaJson = jsonDecode(File('../shared/remote-config/schema.json').readAsStringSync()) as Map<String, Object?>;

  group('bundled defaults', () {
    test('parse with the same validators and are complete', () {
      final settings = DefaultConfig.parse(defaultConfigJson);
      expect(settings.models.roles.keys, containsAll(ModelRole.values));
      expect(settings.models.roles[ModelRole.tutorLlm]!.modelId, 'gemini-4-hydrogen');
      expect(settings.models.roles[ModelRole.tutorTts]!.modelId, 'gemini-3.8-flash-lite-tts');
      expect(settings.thresholds.transcriptionThreshold, 7);
      expect(settings.limits.uploadMaxBytes, 47185920);
      expect(settings.limits.turnVideoMaxBytes, 921600);
      expect(settings.credits.reservationTtlSeconds, 600);
      expect(settings.credits.teacherShardCount, 8);
      expect(settings.consent.minimumAge, 13);
      expect(settings.consent.consentAge, 16);
      expect(settings.flags.values.keys, containsAll(Flag.values));
      expect(settings.flag(Flag.hybridInference), isFalse);
      for (final role in ModelRole.values) {
        expect(settings.isModelAvailable(role), isTrue, reason: role.wire);
      }
    });

    test('every section of the file is also valid on its own through parseSection', () {
      for (final section in ConfigSection.values) {
        final raw = DefaultConfig.sectionsOf(defaultConfigJson)[section];
        final outcome = _parsers[section.parameter]!(raw!);
        expect(outcome, isA<SectionValid<Object?>>(), reason: section.parameter);
      }
    });

    test('credits are not granted by default: the defaults have no initial grant and the request form is on', () {
      final settings = DefaultConfig.parse(defaultConfigJson);
      expect(settings.flag(Flag.creditRequests), isTrue);
      expect(settings.flag(Flag.creditTopUp), isFalse);
      expect(defaultConfigMap['cfg_credits'] as Map, isNot(contains('initialGrantMicro')));
    });

    test('the model pack lists the pinned initial files and the optional Local_TTS voice pack and embedding model', () {
      final pack = DefaultConfig.parse(defaultConfigJson).app.modelPack;
      expect(pack.map((f) => f.id), [
        'silero_vad.onnx',
        'smart-turn-v3.2-int8.onnx',
        'phonon_int8.litertlm',
        'embeddinggemma-2-text-vision-440m.litertlm',
      ]);
      expect(
        pack.where((f) => f.required).every((f) => f.url.contains('55bb908b84109ce15b181c11c43cbf59298a779d')),
        isTrue,
      );
      expect(pack.skip(2).every((f) => !f.required), isTrue);
    });
  });

  group('shared test vectors (Dart validators)', () {
    for (final v in vectors) {
      test('${v['name']}', () {
        final outcome = _parsers[v['section']]!(jsonEncode(v['input']));
        expect(outcome is SectionValid, v['valid'], reason: outcome is SectionInvalid ? outcome.error : '');
      });
    }
  });

  group('shared test vectors (JSON Schema)', () {
    for (final v in vectors) {
      test('${v['name']}', () {
        final section = v['section']! as String;
        final schema = JsonSchema.create({
          r'$schema': schemaJson[r'$schema'],
          'definitions': schemaJson['definitions'],
          r'$ref': '#/definitions/$section',
        });
        final accepted = schema.validate(v['input']).isValid;
        if (v['valid'] == true) {
          expect(accepted, isTrue);
        } else if (_semantic.contains(v['name'])) {
          expect(accepted, isTrue, reason: 'a cross-field rule that only the validators enforce');
        } else {
          expect(accepted, isFalse);
        }
      });
    }
  });

  group('envelope', () {
    test('missing, empty, non-JSON, non-object and wrong-version inputs', () {
      expect(parseSection<int>(null, (_) => 1), isA<SectionMissing<int>>());
      expect(parseSection<int>('  ', (_) => 1), isA<SectionMissing<int>>());
      expect(parseSection<int>('{oops', (_) => 1), isA<SectionInvalid<int>>());
      expect(parseSection<int>('[1]', (_) => 1), isA<SectionInvalid<int>>());
      expect(parseSection<int>('{"v":"1"}', (_) => 1), isA<SectionInvalid<int>>());
      expect(parseSection<int>('{"v":2}', (_) => 1), isA<SectionTooNew<int>>());
      expect(parseSection<int>('{"v":1}', (_) => 1), isA<SectionValid<int>>());
    });

    test('a validator that throws something unexpected is reported as invalid, never crashes', () {
      expect(parseSection<int>('{"v":1}', (_) => throw StateError('boom')), isA<SectionInvalid<int>>());
    });

    test('messages name the path and never a value', () {
      final raw = jsonEncode({...sectionCopy(ConfigSection.consent), 'termsVersion': 12345});
      final outcome = parseSection(raw, parseConsent) as SectionInvalid;
      expect(outcome.error, contains('termsVersion'));
      expect(outcome.error.contains('12345'), isFalse);
    });

    test('version comparison treats missing parts as zero', () {
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('1.10', '1.9'), greaterThan(0));
      expect(compareVersions('16.4', '16.4.1'), lessThan(0));
    });

    test('a missing flag takes the default and an unknown flag is ignored', () {
      final json = {
        'v': 1,
        'flags': {'tutor': false, 'futureFlag': true},
      };
      final flags = parseFlags(json, defaults: {Flag.quiz: true});
      expect(flags.isOn(Flag.tutor), isFalse);
      expect(flags.isOn(Flag.quiz), isTrue);
      expect(flags.isOn(Flag.game), isFalse);
    });
  });
}
