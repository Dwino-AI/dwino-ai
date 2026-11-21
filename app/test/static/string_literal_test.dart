import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'string_literal_check.dart';

void main() {
  test('feature code passes no string literal to text, tooltip, snackbar, dialog or semantics label', () {
    final files = Directory('lib/features').existsSync()
        ? Directory('lib/features').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))
        : const <File>[];
    final violations = [for (final f in files) ...findLiteralViolations(f.path, f.readAsStringSync())];
    expect(violations, isEmpty, reason: 'Use context.tr.* instead:\n${violations.join('\n')}');
  });

  group('checker', () {
    test('flags literals in the covered widgets', () {
      const source = '''
Widget build(BuildContext context) => Column(children: [
  Text('Hello'),
  Text("Hi there", style: s),
  Tooltip(message: 'Open', child: x),
  IconButton(tooltip: 'Close', onPressed: f),
  Semantics(label: 'Board', child: y),
  TextField(decoration: InputDecoration(labelText: 'Email', hintText: 'a@b')),
  AlertDialog(title: Text('Delete?')),
  Toast.show(context, 'Saved'),
]);
''';
      final found = findLiteralViolations('x.dart', source).map((v) => v.literal).toList()..sort();
      expect(found, containsAll(['Hello', 'Hi there', 'Open', 'Close', 'Board', 'Email', 'Delete?', 'Saved']));
    });

    test('allows translations, interpolation-only strings and punctuation', () {
      const source = '''
Column(children: [
  Text(context.tr.common.retry),
  Text(' \${context.tr.auth.termsOfService}'),
  Text(' · '),
  Text('\$count'),
  Tooltip(message: context.tr.common.close, child: x),
  // Text('commented out')
]);
''';
      expect(findLiteralViolations('x.dart', source), isEmpty);
    });

    test('reports the line of a multi-line call', () {
      const source = 'a\nb\nText(\n  \'Oops\',\n)\n';
      expect(findLiteralViolations('x.dart', source).single.line, 3);
    });
  });
}
