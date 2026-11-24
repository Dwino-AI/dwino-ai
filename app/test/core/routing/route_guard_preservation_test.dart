// Preservation (spec: startup-loading-and-browser-capability-rework, task 2, design Property 4, Requirement 3.2).
// For every guard input that is NOT loading, `resolveRedirect` must keep returning what the unfixed code returned.
// The expected values are a golden table captured from the unfixed code: `goldens/route_table.json`.
// Regenerate only after an intended guard change: `UPDATE_ROUTE_TABLE=1 flutter test test/core/routing/route_guard_preservation_test.dart`.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:flutter_test/flutter_test.dart';

const _tableFile = 'test/core/routing/goldens/route_table.json';
const _uid = 'u1';
const _paths = [
  '/',
  '/sign-in',
  '/verify-email',
  '/onboarding',
  '/maintenance',
  '/update-required',
  '/unsupported-browser',
  '/no-access',
  '/not-found',
  '/settings',
  '/settings/account',
  '/account-deleting',
  '/w/p-u1/home',
  '/w/p-u1/credits',
  '/w/p-u1/sessions/s1',
  '/w/t-1/home',
  '/w/foreign/home',
  '/w/bad!id/home',
  '/unknown/page',
];
const _targets = <String?>[
  null,
  '/w/p-u1/sessions/s1',
  '/w/foreign/home',
  '/settings/privacy',
  'https://evil.example/w/p-u1/home',
  '/sign-in',
  '/',
];
const _members = <Set<String>?>[
  null,
  <String>{},
  {'t-1'},
];
const _bools = <bool?>[null, false, true];

/// A deterministic sample of non-loading inputs (fixed seed), each with a path.
List<({GuardInputs inputs, String path})> _cases() {
  final rnd = math.Random(20260521);
  T pick<T>(List<T> l) => l[rnd.nextInt(l.length)];
  final out = <({GuardInputs inputs, String path})>[];
  while (out.length < 1200) {
    final auth = pick(GuardAuth.values);
    final signedIn = auth == GuardAuth.signedIn;
    final inputs = GuardInputs(
      blocking: pick(BlockingState.values),
      auth: auth,
      uid: signedIn ? _uid : null,
      verified: signedIn && rnd.nextBool(),
      onboardingComplete: signedIn ? pick(_bools) : null,
      legalCurrent: signedIn ? pick(_bools) : null,
      memberships: signedIn ? pick(_members) : null,
      lastWorkspaceId: pick(<String?>[null, 't-1', 'gone', 'p-u1']),
      deletionPending: signedIn && rnd.nextBool(),
      targetPath: pick(_targets),
    );
    if (inputs.loading) continue;
    out.add((inputs: inputs, path: pick(_paths)));
  }
  return out;
}

Map<String, Object?> _row(GuardInputs i, String path) {
  final r = resolveRedirect(i, path);
  return {
    'in': '${i.blocking.name}|${i.auth.name}|${i.uid}|${i.verified}|${i.onboardingComplete}|${i.legalCurrent}|'
        '${i.memberships == null ? null : (i.memberships!.toList()..sort()).join(',')}|${i.lastWorkspaceId}|'
        '${i.deletionPending}|${i.targetPath}|$path',
    'redirect': r.redirect,
    'target': r.target.name,
    'store': r.storeValue,
  };
}

void main() {
  test('resolveRedirect on non-loading inputs equals the golden route table captured from the unfixed code', () {
    final rows = [for (final c in _cases()) _row(c.inputs, c.path)];
    final file = File(_tableFile);
    if (Platform.environment['UPDATE_ROUTE_TABLE'] == '1') {
      file.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(rows)}\n');
    }
    final golden = (jsonDecode(file.readAsStringSync()) as List).cast<Map<String, Object?>>();
    expect(rows.length, golden.length);
    for (var i = 0; i < rows.length; i++) {
      expect(rows[i], golden[i], reason: 'row $i changed: ${golden[i]['in']}');
    }
  });

  test('the sample covers redirects, stays and every target change', () {
    final rows = [for (final c in _cases()) _row(c.inputs, c.path)];
    expect(rows.any((r) => r['redirect'] != null), isTrue);
    expect(rows.any((r) => r['redirect'] == null), isTrue);
    expect({for (final r in rows) r['target']}, {'keep', 'store', 'clear'});
  });
}
