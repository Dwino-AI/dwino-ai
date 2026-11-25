import 'dart:async';

import 'package:dwino_ai/core/utils/base_url_runner.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHistory implements PageHistory {
  _FakeHistory(this.href);

  @override
  String href;
  @override
  final String baseUri = 'https://x.test/';
  @override
  Object? state = 'keep';
  final replaced = <String>[];

  @override
  void replace(Object? state, String url) {
    expect(state, this.state);
    href = url;
    replaced.add(url);
  }
}

void main() {
  test('open runs at the base URL and the original URL is restored', () async {
    final h = _FakeHistory('https://x.test/settings');
    String? seen;
    final r = await BaseUrlRunner(h).run(() async {
      seen = h.href;
      return 7;
    });
    expect(r, 7);
    expect(seen, 'https://x.test/');
    expect(h.href, 'https://x.test/settings');
  });

  test('no change when already at the base', () async {
    final h = _FakeHistory('https://x.test/');
    await BaseUrlRunner(h).run(() async {});
    expect(h.replaced, isEmpty);
  });

  test('restore is skipped when the page navigated meanwhile', () async {
    final h = _FakeHistory('https://x.test/settings');
    await BaseUrlRunner(h).run(() async => h.href = 'https://x.test/other');
    expect(h.href, 'https://x.test/other');
    expect(h.replaced, ['https://x.test/']);
  });

  test('concurrent calls restore only after the last finishes', () async {
    final h = _FakeHistory('https://x.test/settings');
    final runner = BaseUrlRunner(h);
    final a = Completer<void>();
    final b = Completer<void>();
    final fa = runner.run(() => a.future);
    final fb = runner.run(() => b.future);
    a.complete();
    await fa;
    expect(h.href, 'https://x.test/');
    b.complete();
    await fb;
    expect(h.href, 'https://x.test/settings');
    expect(h.replaced, ['https://x.test/', 'https://x.test/settings']);
  });

  test('restores when open throws', () async {
    final h = _FakeHistory('https://x.test/settings');
    await expectLater(BaseUrlRunner(h).run<void>(() async => throw StateError('x')), throwsStateError);
    expect(h.href, 'https://x.test/settings');
  });
}
