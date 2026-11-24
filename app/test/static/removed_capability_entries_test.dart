// Spec: startup-loading-and-browser-capability-rework, task 3.23 (Requirements 2.11a, 2.11c).
// Probes, capability ids, analytics names, messages and fallbacks for baseline APIs, the microphone, OPFS, threads and
// cross-origin isolation are gone. The exact `Probe` enum and the model store and Retrieval_Index wiring are checked in
// lazy_probes_property_test.dart and fallback_model_store_test.dart, so this file covers the rest.
import 'dart:convert';
import 'dart:io';

import 'package:dwino_ai/core/capability/capability_types.dart';
import 'package:flutter_test/flutter_test.dart';

import 'architecture_check_test.dart' show dartFiles, rel;

/// Identifiers of removed probes, capability ids and screens. Matched in code, comments excluded.
final _removedIdentifier = RegExp(
  r'\b(indexedDb|webAssembly|wasmThreads|crossOriginIsolated|audioWorklet|mediaRecorder|originPrivateFileSystem|'
  r'cacheStorage|localStorage|microphoneApi|microphoneProbe|opfs|IndexedDbRequiredNotice|StorageUnavailable)\b',
  caseSensitive: false,
);

/// Words that would name a removed entry in a capability id, an analytics name or a message key or text.
final _removedWord = RegExp(
  r'indexed.?db|web.?assembly|wasm|cross.?origin|audio.?worklet|media.?recorder|opfs|origin.?private|cache.?storage|'
  r'local.?storage|session.?storage|storage.?unavailable|run.?only|mediaDevices|micFailed|mic.?probe|microphone.?api',
  caseSensitive: false,
);

String _withoutComments(String source) => source.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

void main() {
  group('capability ids and analytics names', () {
    final types = _withoutComments(File('lib/core/capability/capability_types.dart').readAsStringSync());

    test('Feature ids and codes, which are the analytics feature names, are the remaining features only', () {
      expect(Feature.values.map((f) => f.code).toSet(), {
        'vad',
        'turn_detector',
        'local_tts',
        'retrieval',
        'video_encoder',
        'hybrid',
      });
      expect(types, isNot(contains(_removedIdentifier)));
    });

    test('no microphone entry exists among the probes or features', () {
      expect(types, isNot(contains(RegExp(r'microphone|\bmic\b', caseSensitive: false))));
    });

    test('analytics events and the probe sources contain no removed entry', () {
      for (final path in [
        'lib/core/services/telemetry/analytics_events.dart',
        'lib/core/capability/capability_providers.dart',
        'lib/core/capability/probes/platform_probes.dart',
        'lib/core/capability/probes/platform_specific_probes_web.dart',
        'lib/core/capability/probes/platform_specific_probes_io.dart',
        'lib/core/capability/probes/platform_specific_probes_stub.dart',
      ]) {
        expect(_withoutComments(File(path).readAsStringSync()), isNot(contains(_removedIdentifier)), reason: path);
      }
    });
  });

  group('translations', () {
    void flatten(Object? node, String prefix, Map<String, String> out) {
      if (node is Map) {
        node.forEach((k, v) => flatten(v, prefix.isEmpty ? '$k' : '$prefix.$k', out));
      } else {
        out[prefix] = '$node';
      }
    }

    final files = Directory('lib/i18n').listSync().whereType<File>().where((f) => f.path.endsWith('.i18n.json'));

    test('there is at least one language file', () => expect(files, isNotEmpty));

    for (final file in files) {
      test('${file.uri.pathSegments.last} has no key or text about the removed entries', () {
        final entries = <String, String>{};
        flatten(jsonDecode(file.readAsStringSync()), '', entries);
        final offenders = [
          for (final e in entries.entries)
            if (_removedWord.hasMatch(e.key) || _removedWord.hasMatch(e.value)) e.key,
        ];
        expect(offenders, isEmpty);
        expect(entries.keys.where((k) => k.startsWith('turn.mic') || k.startsWith('capability.')), isNotEmpty);
      });
    }
  });

  group('app sources', () {
    final sources = {for (final f in dartFiles('lib')) rel(f): _withoutComments(f.readAsStringSync())};

    test('no source references the removed notices or capability ids', () {
      final offenders = [
        for (final e in sources.entries)
          if (e.value.contains(_removedIdentifier) &&
              // Platform APIs are allowed outside capability code, e.g. the model store's own OPFS and Cache Storage.
              !e.key.startsWith('core/models/store/'))
            e.key,
      ];
      expect(offenders, isEmpty);
    });

    test('ensure is only called with the remaining features', () {
      final call = RegExp(r'\.ensure\(\s*([^)]*)\)');
      final features = {for (final f in Feature.values) 'Feature.${f.name}'};
      final offenders = <String>[];
      for (final e in sources.entries) {
        for (final m in call.allMatches(e.value)) {
          final arg = m.group(1)!.trim();
          if (!features.contains(arg)) offenders.add('${e.key}: ensure($arg)');
        }
      }
      expect(offenders, isEmpty);
    });

    test('the microphone, the model store and the Retrieval_Index storage never call ensure', () {
      for (final e in sources.entries) {
        final inScope =
            e.key.startsWith('features/tutor/voice/') ||
            e.key.startsWith('core/models/store/') ||
            e.key.contains('retrieval_index') ||
            e.key.contains('index_storage');
        if (inScope) expect(e.value, isNot(contains('.ensure(')), reason: e.key);
      }
    });

    test('no app source opens an in-memory database', () {
      final offenders = [
        for (final e in sources.entries)
          if (RegExp(r':memory:|openInMemory|\.inMemory\(|sqlite3\.memory').hasMatch(e.value)) e.key,
      ];
      expect(offenders, isEmpty);
    });
  });
}
