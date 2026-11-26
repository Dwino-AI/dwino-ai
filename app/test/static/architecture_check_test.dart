// Static checks of the architecture rules (design "Layering rules", Requirements 17.12, 37.6, 41). They read the
// source files, so they run in CI with the other tests.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<File> dartFiles(String dir, {bool generated = false}) => [
  for (final f in Directory(dir).listSync(recursive: true).whereType<File>())
    if (f.path.endsWith('.dart') && (generated || !f.path.contains('/generated/'))) f,
];

String rel(File f) => f.path.substring('lib/'.length);

final _import = RegExp(r"^import '([^']+)'", multiLine: true);

Iterable<String> importsOf(File f) => _import.allMatches(f.readAsStringSync()).map((m) => m.group(1)!);

void main() {
  test('print and debugPrint appear only in the redacting logger (it is the one sink)', () {
    final offenders = <String>[];
    for (final f in dartFiles('lib')) {
      if (rel(f) == 'core/utils/app_log.dart') continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (RegExp(r'(^|[^\w.])(print|debugPrint)\(').hasMatch(line)) offenders.add('${rel(f)}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('no shift by 31 or more in lib: on the web it does not give the Dart result', () {
    final offenders = <String>[];
    final shift = RegExp(r'<<\s*(\d+)');
    for (final f in dartFiles('lib')) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        for (final m in shift.allMatches(lines[i])) {
          if (int.parse(m.group(1)!) >= 31) offenders.add('${rel(f)}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'Write the number out, or multiply');
  });

  group('package boundaries', () {
    const firestoreAllowed = [
      'bootstrap/bootstrap.dart',
      'core/credits/client_credit_service.dart',
      'core/data/',
      'core/services/export_json.dart',
      'core/services/firestore_account_deletion.dart',
      'core/services/firestore_data_export.dart',
      'core/services/firestore_provider.dart',
      'core/services/sign_out_coordinator.dart',
    ];

    test('cloud_firestore is imported only by the Firestore implementations and their helpers', () {
      final offenders = [
        for (final f in dartFiles('lib'))
          if (importsOf(f).any((i) => i.startsWith('package:cloud_firestore/')) &&
              !firestoreAllowed.any((a) => rel(f) == a || (a.endsWith('/') && rel(f).startsWith(a))))
            rel(f),
      ];
      expect(offenders, isEmpty);
    });

    test('firebase_ai is imported only by the cloud endpoint', () {
      final offenders = [
        for (final f in dartFiles('lib'))
          if (importsOf(f).any((i) => i.startsWith('package:firebase_ai/')) &&
              rel(f) != 'core/ai/firebase_ai_endpoint.dart')
            rel(f),
      ];
      expect(offenders, isEmpty);
    });
  });

  group('pure logic', () {
    // Requirement 41.8: this logic has no Flutter, Riverpod, router or Firebase imports, so its tests run without a
    // device. A file is added here when it is written as pure logic.
    const pureFiles = [
      'core/credits/credit_math.dart',
      'core/credits/credit_markers.dart',
      'core/credits/pending_calls.dart',
      'core/credits/settlement_plan.dart',
      'core/capability/capability_resolver.dart',
      'core/capability/capability_types.dart',
      'core/capability/self_test_judges.dart',
      'core/capability/self_test_runner.dart',
      'core/capability/support_matrix.dart',
      'core/perf/frame_stats.dart',
      'core/remote_config/section_parsers.dart',
      'core/routing/route_guard.dart',
      'core/search/embedder_self_test.dart',
      'core/search/index_chunker.dart',
      'core/search/index_types.dart',
      'core/search/retrieval_index.dart',
      'core/search/retrieval_service.dart',
      'core/search/semantic_status.dart',
      'core/search/text_embedder.dart',
      'core/search/sync/index_sync_engine.dart',
      'core/search/sync/sync_sources.dart',
      'core/search/sync/sync_types.dart',
      'core/services/app_update/update_logic.dart',
      'core/services/connectivity_state.dart',
      'core/utils/backoff.dart',
      'core/utils/server_clock.dart',
      'features/tutor/ai/context_builder.dart',
      'features/tutor/ai/reply_parser.dart',
      'features/tutor/ai/svg_sanitizer.dart',
      'features/tutor/ai/text_edits.dart',
      'features/tutor/ai/tools.dart',
      'features/tutor/ai/transcription_scheduler.dart',
      'features/tutor/playback/action_translator.dart',
      'features/tutor/playback/playback_engine.dart',
      'features/tutor/speech/speech_chunker.dart',
      'features/tutor/voice/rechunker.dart',
      'features/tutor/voice/silero_input.dart',
      'features/tutor/voice/silero_speech_gate.dart',
      'features/tutor/voice/smart_turn_input.dart',
      'features/tutor/voice/turn_state_machine.dart',
    ];
    const pureDirectories = ['features/tutor/board/model/', 'features/tutor/board/plot/'];
    final forbidden = RegExp(
      r'^(package:(flutter|flutter_riverpod|riverpod_annotation|go_router|cloud_firestore|firebase_[a-z_]+)/|dart:(ui|io|html|js_interop))',
    );

    test('the listed pure files exist and import no Flutter, router or Firebase package', () {
      final problems = <String>[];
      for (final path in pureFiles) {
        final f = File('lib/$path');
        if (!f.existsSync()) {
          problems.add('missing: $path');
          continue;
        }
        for (final i in importsOf(f)) {
          if (forbidden.hasMatch(i)) problems.add('$path imports $i');
        }
      }
      for (final dir in pureDirectories) {
        for (final f in dartFiles('lib/$dir')) {
          for (final i in importsOf(f)) {
            if (forbidden.hasMatch(i)) problems.add('${rel(f)} imports $i');
          }
        }
      }
      expect(problems, isEmpty);
    });
  });

  group('layers', () {
    // Shared code (core) does not depend on features, and features use each other only through the pairs below.
    // Both lists were written down when this check was added: they can shrink, and a new entry needs a decision.
    const coreToFeatures = {
      'core/capability/capability_providers.dart',
      'core/routing/app_router.dart',
      'core/routing/guard_inputs_provider.dart',
      'core/search/index_sync_providers.dart',
      'core/state/user_providers.dart',
    };

    test('core imports features only in the recorded files', () {
      final offenders = <String>{
        for (final f in dartFiles('lib/core'))
          if (importsOf(f).any((i) => i.startsWith('package:dwino_ai/features/'))) rel(f),
      };
      expect(offenders.difference(coreToFeatures), isEmpty, reason: 'Move shared code into core instead');
    });

    const featurePairs = {
      'account>auth',
      'account>credits',
      'account>onboarding',
      'credits>onboarding',
      'credits>workspace',
      'home>companion',
      'home>credits',
      'home>workspace',
      'memory>workspace',
      'search>models',
      'session>credits',
      'session>models',
      'session>system',
      'session>tutor',
      'session>workspace',
      'settings>account',
      'settings>models',
      'settings>tutor',
      'tutor>workspace',
      'workspace>credits',
    };

    test('a feature imports another feature only in the recorded pairs', () {
      final found = <String>{};
      for (final f in dartFiles('lib/features')) {
        final own = rel(f).split('/')[1];
        for (final i in importsOf(f)) {
          final m = RegExp(r'^package:dwino_ai/features/([a-z_]+)/').firstMatch(i);
          if (m != null && m.group(1) != own) found.add('$own>${m.group(1)}');
        }
      }
      expect(found.difference(featurePairs), isEmpty, reason: 'Put what both features need in core');
    });
  });

  group('design tokens', () {
    // Requirement 37.6. These files predate the check (the sign-in screen styles the Firebase UI widgets); new
    // feature code takes colours and spacing from the tokens.
    const exempt = {
      'features/auth/login_page.dart',
      'features/auth/widgets/auth_theme_provider.dart',
      'features/tutor/board/board_view.dart',
    };

    test('feature code has no literal colours or literal paddings and gaps', () {
      final color = RegExp(r'Color\(0x|Colors\.(?!transparent)[a-z]');
      final spacing = RegExp(
        r'EdgeInsets\.(all|symmetric|only|fromLTRB)\([^)]*\b\d+(\.\d+)?\b|SizedBox\((width|height): \d',
      );
      final offenders = <String>[];
      for (final f in dartFiles('lib/features')) {
        if (exempt.contains(rel(f))) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          if (color.hasMatch(line) || (spacing.hasMatch(line) && !line.contains('Dwino'))) {
            offenders.add('${rel(f)}:${i + 1}');
          }
        }
      }
      expect(offenders, isEmpty, reason: 'Use context.colors and DwinoSpacing');
    });
  });
}
