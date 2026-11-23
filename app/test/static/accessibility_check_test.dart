import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Requirement 39.2, 39.10: every icon-only control has a label. `IconButton` needs a `tooltip` (which is also its
/// semantic label), and the shared `IconAction` takes a required label. Text inside controls is already covered by
/// the string-literal check.
void main() {
  test('every IconButton in lib has a tooltip', () {
    final problems = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.contains('/generated/')) continue;
      final source = file.readAsStringSync();
      for (final match in RegExp(r'IconButton(?:\.\w+)?\(').allMatches(source)) {
        var depth = 0;
        var end = match.end - 1;
        for (; end < source.length; end++) {
          if (source[end] == '(') depth++;
          if (source[end] == ')' && --depth == 0) break;
        }
        final body = source.substring(match.start, end);
        if (!body.contains('tooltip:')) {
          problems.add('${file.path}:${source.substring(0, match.start).split('\n').length}');
        }
      }
    }
    expect(problems, isEmpty, reason: 'Give each IconButton a tooltip from the translations');
  });

  test('no feature code turns off the text scale (Requirement 39.3)', () {
    final offenders = <String>[];
    for (final file in Directory('lib/features').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('TextScaler.noScaling')) offenders.add('${file.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty, reason: 'Text must follow the platform scale up to 200%');
  });
}
