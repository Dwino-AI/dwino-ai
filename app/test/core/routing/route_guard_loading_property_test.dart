// Feature: startup-loading-and-browser-capability-rework, Property 1: Bug Condition
// (loading page has a Material ancestor and is inert). Guard part, Requirements 2.3a and 3.2.
// While `GuardInputs.loading` is true, `resolveRedirect` stays on the requested location and keeps the stored
// Target_Path. When the inputs become ready, the result equals the result with those inputs from the start.
import 'package:dwino_ai/core/routing/route_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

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
  'https://evil.example/x',
];

/// `deletionPending` is never set here on purpose: a pending deletion is known locally, not loaded, so the guard
/// moves to /account-deleting even while the profile loads. Those inputs are outside this property.
/// Inputs the guard cannot decide on yet: auth unknown, or a verified signed-in user with a missing profile part.
final _loadingInputs =
    combine4(
      boolean(),
      combine3(boolean(), boolean(), boolean()),
      constantFrom<String?>([null, 't-1', 'gone', 'p-u1']),
      constantFrom(_targets),
    ).map((v) {
      final (authUnknown, (onboardingKnown, legalKnown, onboardingDone), last, target) = v;
      if (authUnknown) {
        return GuardInputs(lastWorkspaceId: last, targetPath: target);
      }
      // Signed in and verified, with at least one of onboarding or legal still unknown (memberships unknown too).
      final missingOnboarding = !onboardingKnown;
      final missingLegal = !legalKnown || onboardingKnown;
      return GuardInputs(
        auth: GuardAuth.signedIn,
        uid: _uid,
        verified: true,
        onboardingComplete: missingOnboarding ? null : onboardingDone,
        legalCurrent: missingLegal ? null : true,
        lastWorkspaceId: last,
        targetPath: target,
      );
    });

/// The same inputs after the missing parts arrived.
GuardInputs _ready(GuardInputs i, {required bool setupDone, required Set<String> members}) {
  if (i.auth == GuardAuth.unknown) {
    return GuardInputs(
      auth: GuardAuth.signedIn,
      uid: _uid,
      verified: true,
      onboardingComplete: setupDone,
      legalCurrent: setupDone,
      memberships: members,
      lastWorkspaceId: i.lastWorkspaceId,
      targetPath: i.targetPath,
    );
  }
  return GuardInputs(
    auth: i.auth,
    uid: i.uid,
    verified: i.verified,
    onboardingComplete: i.onboardingComplete ?? setupDone,
    legalCurrent: i.legalCurrent ?? setupDone,
    memberships: members,
    lastWorkspaceId: i.lastWorkspaceId,
    targetPath: i.targetPath,
  );
}

void main() {
  property(
    'Property 1: loading inputs never redirect, change no Target_Path, and ready inputs match a fresh start',
    () {
      forAll(
        combine4(
          _loadingInputs,
          constantFrom(_paths),
          boolean(),
          constantFrom<Set<String>>([
            <String>{},
            {'t-1'},
          ]),
        ),
        (v) {
          final (loading, path, setupDone, members) = v;
          expect(loading.loading, isTrue);

          final during = resolveRedirect(loading, path);
          expect(during.redirect, isNull, reason: 'loading $loading at $path');
          expect(during.target, TargetChange.keep);

          // Evaluate while loading first, then when ready; compare with a fresh evaluation of the same ready inputs.
          final ready = _ready(loading, setupDone: setupDone, members: members);
          expect(ready.loading, isFalse);
          final after = resolveRedirect(ready, path);
          final fromStart = resolveRedirect(_ready(loading, setupDone: setupDone, members: members), path);
          expect(after.toString(), fromStart.toString());
        },
      );
    },
  );

  test('a loading input at a requested path keeps that location (example)', () {
    const loading = GuardInputs(targetPath: '/settings/privacy');
    expect(loading.loading, isTrue);
    expect(resolveRedirect(loading, '/w/p-u1/home').redirect, isNull);
    expect(resolveRedirect(loading, '/w/p-u1/home').target, TargetChange.keep);
  });
}
