import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

const _uid = 'u1';
const _personal = 'p-u1';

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

const _targets = [
  null,
  '/w/p-u1/sessions/s1',
  '/w/foreign/home',
  '/settings/privacy',
  'https://evil.example/w/p-u1/home',
  '//evil.example/x',
  '/sign-in',
  '/',
  '/not/a/route',
];

GuardInputs _apply(GuardInputs i, GuardResult r) => switch (r.target) {
  TargetChange.keep => i,
  TargetChange.store => i.withTarget(r.storeValue),
  TargetChange.clear => i.withTarget(null),
};

final _inputs =
    combine3(
      combine4(
        constantFrom(BlockingState.values),
        constantFrom(GuardAuth.values),
        boolean(),
        constantFrom<bool?>([null, false, true]),
      ),
      combine4(
        constantFrom<bool?>([null, false, true]),
        constantFrom<Set<String>?>([
          null,
          <String>{},
          {'t-1'},
        ]),
        constantFrom<String?>([null, 't-1', 'gone', _personal]),
        boolean(),
      ),
      constantFrom(_targets),
    ).map((v) {
      final ((blocking, auth, verified, onboarding), (legal, members, last, deleting), target) = v;
      return GuardInputs(
        blocking: blocking,
        auth: auth,
        uid: auth == GuardAuth.signedIn ? _uid : null,
        verified: auth == GuardAuth.signedIn && verified,
        onboardingComplete: auth == GuardAuth.signedIn ? onboarding : null,
        legalCurrent: auth == GuardAuth.signedIn ? legal : null,
        memberships: auth == GuardAuth.signedIn ? members : null,
        lastWorkspaceId: last,
        deletionPending: auth == GuardAuth.signedIn && deleting,
        targetPath: target,
      );
    });

void main() {
  // Feature: dwino-ai-platform, Property 55: Route guard resolution
  property('Feature: dwino-ai-platform, Property 55: Route guard resolution (fixed point, no loops)', () {
    forAll(combine2(_inputs, constantFrom(_paths)), (v) {
      final (inputs, path) = v;
      var current = inputs;
      var location = path;
      // Following redirects settles within a few steps and the destination stays put.
      for (var hops = 0; hops < 4; hops++) {
        final r = resolveRedirect(current, location);
        current = _apply(current, r);
        if (r.redirect == null) return;
        location = r.redirect!;
      }
      fail('redirect loop from $path with $inputs');
    });
  });

  property('Feature: dwino-ai-platform, Property 55: Route guard resolution (evaluation order)', () {
    forAll(combine2(_inputs, constantFrom(_paths)), (v) {
      final (i, path) = v;
      final r = resolveRedirect(i, path);
      final destination = r.redirect ?? path;
      final protected = isProtectedPath(path) || workspaceIdOf(path) != null;
      if (i.blocking != BlockingState.none) {
        expect(AppPaths.blocking, contains(destination));
        return;
      }
      if (AppPaths.alwaysReachable.contains(path) || i.auth == GuardAuth.unknown) {
        expect(r.redirect, isNull);
        return;
      }
      if (i.auth == GuardAuth.signedOut) {
        if (protected) {
          expect(destination, AppPaths.signIn);
          expect(r.target == TargetChange.store, sanitizeTargetPath(path) != null);
        }
        expect(destination, isNot(startsWith('/w/')));
        return;
      }
      if (!i.verified) {
        if (protected) expect(destination, AppPaths.verifyEmail);
        return;
      }
      if (i.deletionPending) {
        // A pending deletion resumes before every other screen and keeps no Target_Path.
        expect(destination, AppPaths.accountDeleting);
        expect(r.target, isNot(TargetChange.store));
        return;
      }
      if (path == AppPaths.accountDeleting) {
        expect(destination, isNot(AppPaths.accountDeleting));
        return;
      }
      if (i.onboardingComplete == null || i.legalCurrent == null) {
        expect(r.redirect, isNull);
        return;
      }
      if (!i.setupComplete) {
        if (protected) expect(destination, AppPaths.onboarding);
        return;
      }
      if (i.memberships == null) {
        expect(r.redirect, isNull);
        return;
      }
      // A workspace destination is always one the user may open.
      final ws = workspaceIdOf(destination);
      if (ws != null && r.redirect != null) expect(i.allowedWorkspaces, contains(ws));
      if (path == '/w/foreign/home') expect(destination, AppPaths.noAccess);
      if (path == '/w/bad!id/home') expect(destination, AppPaths.notFound);
    });
  });

  property(
    'Feature: dwino-ai-platform, Property 55: Route guard resolution (target restored once, external replaced)',
    () {
      forAll(_inputs, (i) {
        if (i.blocking != BlockingState.none || i.auth != GuardAuth.signedIn || !i.verified) return;
        if (!i.setupComplete || i.memberships == null) return;
        final first = resolveRedirect(i, AppPaths.root);
        final valid = sanitizeTargetPath(i.targetPath);
        final usable = valid != null && workspaceIdOf(valid) != null
            ? i.allowedWorkspaces.contains(workspaceIdOf(valid))
            : valid != null;
        if (usable) {
          expect(first.redirect, valid);
          expect(first.target, TargetChange.clear);
        } else {
          expect(first.redirect, startsWith('/w/'));
          expect(first.redirect, endsWith('/home'));
        }
        // Once cleared, the root never leads to the old target again.
        final second = resolveRedirect(_apply(i, first), AppPaths.root);
        expect(second.redirect, endsWith('/home'));
        expect(second.target, TargetChange.keep);
      });
    },
  );

  test('target paths must be internal routes', () {
    expect(sanitizeTargetPath('/w/p-u1/sessions/s1'), '/w/p-u1/sessions/s1');
    expect(sanitizeTargetPath('/w/p-u1/home?x=1'), '/w/p-u1/home');
    expect(sanitizeTargetPath('https://evil.example/w/p-u1/home'), isNull);
    expect(sanitizeTargetPath('//evil.example/w/p-u1/home'), isNull);
    expect(sanitizeTargetPath('/sign-in'), isNull);
    expect(sanitizeTargetPath('/w/${'a' * 600}/home'), isNull);
    expect(sanitizeTargetPath('/w/bad!id/home'), isNull);
  });

  test('switching workspace keeps the sub-path except for sessions', () {
    expect(switchWorkspacePath('/w/a/credits', 'b'), '/w/b/credits');
    expect(switchWorkspacePath('/w/a/sessions/s1', 'b'), '/w/b/home');
    expect(switchWorkspacePath('/settings', 'b'), '/w/b/home');
  });
}
