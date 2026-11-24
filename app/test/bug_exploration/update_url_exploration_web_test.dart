@TestOn('chrome')
library;

// Bug condition exploration, issue B: the version file is requested from the base-href root, whatever the route.
import 'dart:js_interop';

import 'package:dwino_ai/core/services/app_update/build_source_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

void main() {
  test('on route /a/b the version file is requested at /version.json', () async {
    final base = web.document.createElement('base') as web.HTMLBaseElement..href = '/';
    web.document.head!.append(base);
    web.window.history.pushState(null, '', '/a/b');
    web.window.performance.clearResourceTimings();

    await readDeployedBuild();
    // The browser adds a fetch's resource entry only after the response is finished; an unread body can take a moment.
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final paths = [for (final e in web.window.performance.getEntriesByType('resource').toDart) Uri.parse(e.name).path]
        .where((p) => p.endsWith('version.json'))
        .toList();
    expect(paths, ['/version.json']);
  });
}
