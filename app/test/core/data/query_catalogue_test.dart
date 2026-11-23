import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps `tests/query-plan/queries.json` in step with the code: a new `where`, `orderBy` or `collectionGroup` call
/// anywhere in `lib` (generated code excluded) changes the count of its file and fails here until the catalogue, and
/// so the declared-index check, is updated.
void main() {
  test('the query catalogue covers every query-building call in lib', () {
    final catalogue = jsonDecode(File('../tests/query-plan/queries.json').readAsStringSync()) as Map<String, Object?>;
    final expected = (catalogue['sourceMarkers'] as Map<String, Object?>).cast<String, int>();
    final pattern = RegExp(r"\.where\(\s*'|\.orderBy\(\s*'|collectionGroup\(");
    final actual = <String, int>{};
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = file.path.substring('lib/'.length);
      if (!path.endsWith('.dart') || path.startsWith('generated/')) continue;
      final count = pattern.allMatches(file.readAsStringSync()).length;
      if (count > 0) actual[path] = count;
    }
    expect(actual, expected, reason: 'Update tests/query-plan/queries.json and firestore.indexes.json');
  });
}
