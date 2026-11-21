// Fails when a secondary locale lacks keys of the base locale, or has keys the base locale does not have.
// Usage: dart run tool/check_translations.dart
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  Directory('build/slang').createSync(recursive: true);
  final result = await Process.run('dart', ['run', 'slang', 'analyze', '--outdir=build/slang']);
  if (result.exitCode != 0) {
    stderr.write(result.stderr);
    exit(result.exitCode);
  }
  var failed = false;
  for (final name in ['_missing_translations.json', '_unused_translations.json']) {
    final json = jsonDecode(File('build/slang/$name').readAsStringSync()) as Map<String, Object?>;
    final problems = Map.of(json)..remove('@@info');
    if (problems.isNotEmpty) {
      failed = true;
      stderr.writeln('$name:\n${const JsonEncoder.withIndent('  ').convert(problems)}');
    }
  }
  if (failed) exit(1);
  stdout.writeln('Translations are complete and consistent.');
}
