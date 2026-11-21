import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Keeps `tests/query-plan/queries.json` in step with the repositories: a new `where`, `orderBy` or
/// `collectionGroup` call changes the count and fails here until the catalogue (and so the index check) is updated.
void main() {
  test('the query catalogue covers every query-building call of the Firestore repositories', () {
    final catalogue = jsonDecode(File('../tests/query-plan/queries.json').readAsStringSync()) as Map<String, Object?>;
    final expected = (catalogue['sourceMarkers'] as Map<String, Object?>).cast<String, int>();
    final pattern = RegExp(r'\.where\(|\.orderBy\(|collectionGroup\(');
    final actual = <String, int>{};
    for (final file in Directory('lib/core/data/repositories/firestore').listSync().whereType<File>()) {
      final count = pattern.allMatches(file.readAsStringSync()).length;
      if (count > 0) actual[file.uri.pathSegments.last] = count;
    }
    expect(actual, expected, reason: 'Update tests/query-plan/queries.json and firestore.indexes.json');
  });
}
