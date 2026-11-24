// The Route_Guard as a pure function (Requirement 3, Property 55). No Flutter or Firebase imports.
import 'package:dwino_ai/core/routing/paths.dart';

enum BlockingState { none, updateRequired, maintenance, unsupportedBrowser }

enum GuardAuth { unknown, signedOut, signedIn }

/// The immutable snapshot that the guard evaluates. Null fields are still loading.
class GuardInputs {
  final BlockingState blocking;
  final GuardAuth auth;
  final String? uid;

  /// Email verified, or a Google or Apple identity.
  final bool verified;

  /// Null while the User_Profile is loading; false when it does not exist yet.
  final bool? onboardingComplete;

  /// The accepted terms and privacy versions are the current ones (Requirement 4.6). Null while loading.
  final bool? legalCurrent;

  /// Workspace ids of the user's Memberships. Null while loading.
  final Set<String>? memberships;
  final String? lastWorkspaceId;

  /// The user confirmed account deletion and it has not finished (Requirement 6.4). Every screen except the deletion
  /// progress screen is closed until it completes.
  final bool deletionPending;

  /// The stored Target_Path, if any and not expired.
  final String? targetPath;

  const GuardInputs({
    this.blocking = BlockingState.none,
    this.auth = GuardAuth.unknown,
    this.uid,
    this.verified = false,
    this.onboardingComplete,
    this.legalCurrent,
    this.memberships,
    this.lastWorkspaceId,
    this.deletionPending = false,
    this.targetPath,
  });

  /// The same inputs with another stored Target_Path.
  GuardInputs withTarget(String? target) => GuardInputs(
    blocking: blocking,
    auth: auth,
    uid: uid,
    verified: verified,
    onboardingComplete: onboardingComplete,
    legalCurrent: legalCurrent,
    memberships: memberships,
    lastWorkspaceId: lastWorkspaceId,
    deletionPending: deletionPending,
    targetPath: target,
  );

  String? get personalWorkspaceId => uid == null ? null : 'p-$uid';

  /// The user can open these workspaces. The Personal_Workspace counts before its Membership listener catches up.
  Set<String> get allowedWorkspaces => {...?memberships, ?personalWorkspaceId};

  bool get setupComplete => onboardingComplete == true && legalCurrent == true;

  /// The guard cannot decide yet; the app shows its splash instead of a screen that might be redirected away.
  bool get loading =>
      blocking == BlockingState.none &&
      (auth == GuardAuth.unknown ||
          (auth == GuardAuth.signedIn &&
              verified &&
              (onboardingComplete == null || legalCurrent == null || (setupComplete && memberships == null))));

  @override
  bool operator ==(Object other) =>
      other is GuardInputs &&
      other.blocking == blocking &&
      other.auth == auth &&
      other.uid == uid &&
      other.verified == verified &&
      other.onboardingComplete == onboardingComplete &&
      other.legalCurrent == legalCurrent &&
      _setEquals(other.memberships, memberships) &&
      other.lastWorkspaceId == lastWorkspaceId &&
      other.deletionPending == deletionPending &&
      other.targetPath == targetPath;

  @override
  int get hashCode => Object.hash(
    blocking,
    auth,
    uid,
    verified,
    onboardingComplete,
    legalCurrent,
    memberships == null ? null : Object.hashAllUnordered(memberships!),
    lastWorkspaceId,
    deletionPending,
    targetPath,
  );
}

bool _setEquals(Set<String>? a, Set<String>? b) =>
    identical(a, b) || (a != null && b != null && a.length == b.length && a.containsAll(b));

enum TargetChange { keep, store, clear }

/// Where to go, and what to do with the stored Target_Path.
class GuardResult {
  /// Null means stay on the requested location.
  final String? redirect;
  final TargetChange target;

  /// The value to store when [target] is [TargetChange.store].
  final String? storeValue;

  const GuardResult.stay() : redirect = null, target = TargetChange.keep, storeValue = null;
  const GuardResult.go(this.redirect) : target = TargetChange.keep, storeValue = null;
  const GuardResult.goAndStore(this.redirect, String this.storeValue) : target = TargetChange.store;
  const GuardResult.goAndClear(this.redirect) : target = TargetChange.clear, storeValue = null;

  @override
  String toString() => 'GuardResult($redirect, $target, $storeValue)';
}

const int kMaxTargetPathLength = 512;

/// Accepts only an internal absolute path of a known protected route, shorter than 512 characters
/// (Requirement 3.14). Query strings and fragments are not kept.
String? sanitizeTargetPath(String? raw) {
  if (raw == null || raw.isEmpty || raw.length >= kMaxTargetPathLength) return null;
  if (!raw.startsWith('/') || raw.startsWith('//') || raw.contains('\\')) return null;
  final Uri uri;
  try {
    uri = Uri.parse(raw);
  } on FormatException {
    return null;
  }
  if (uri.hasScheme || uri.hasAuthority) return null;
  final path = uri.path;
  if (path == AppPaths.root || !isProtectedPath(path)) return null;
  // Every path parameter must have the id format.
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  if (segments.first == 'w' && !kIdPattern.hasMatch(segments[1])) return null;
  if (segments.length == 4 && segments[2] == 'sessions' && !kIdPattern.hasMatch(segments[3])) return null;
  return path;
}

String _blockingPath(BlockingState b) => switch (b) {
  BlockingState.updateRequired => AppPaths.updateRequired,
  BlockingState.maintenance => AppPaths.maintenance,
  BlockingState.unsupportedBrowser => AppPaths.unsupportedBrowser,
  BlockingState.none => throw StateError('not blocking'),
};

/// The destination for [requested] (a path, without query) under [inputs]. First match wins:
/// blocking state, auth unknown, signed out, unverified, pending deletion, onboarding or newer terms, setup complete,
/// workspace access.
/// Every redirect target is a fixed point for the same inputs, so no redirect loop exists.
GuardResult resolveRedirect(GuardInputs inputs, String requested) {
  final path = requested.isEmpty ? AppPaths.root : requested;
  GuardResult goTo(String target) => target == path ? const GuardResult.stay() : GuardResult.go(target);

  // 1. Blocking states. Their screens are exempt from every later rule.
  if (inputs.blocking != BlockingState.none) return goTo(_blockingPath(inputs.blocking));
  if (AppPaths.alwaysReachable.contains(path)) return const GuardResult.stay();

  // 2. Auth not known yet: stay (the app shows its splash), never flash the sign-in screen.
  if (inputs.auth == GuardAuth.unknown) return const GuardResult.stay();

  final protected = isProtectedPath(path) || workspaceIdOf(path) != null;
  final target = sanitizeTargetPath(path);
  GuardResult send(String to) {
    if (to == path) return const GuardResult.stay();
    return target == null ? GuardResult.go(to) : GuardResult.goAndStore(to, target);
  }

  // 3. Signed out.
  if (inputs.auth == GuardAuth.signedOut) {
    if (path == AppPaths.signIn) return const GuardResult.stay();
    if (protected ||
        AppPaths.setup.contains(path) ||
        AppPaths.blocking.contains(path) ||
        path == AppPaths.accountDeleting) {
      return send(AppPaths.signIn);
    }
    return const GuardResult.stay();
  }

  // 4. Signed in with an unverified email and password account.
  if (!inputs.verified) {
    if (path == AppPaths.verifyEmail) return const GuardResult.stay();
    if (protected ||
        AppPaths.setup.contains(path) ||
        AppPaths.blocking.contains(path) ||
        path == AppPaths.accountDeleting) {
      return send(AppPaths.verifyEmail);
    }
    return const GuardResult.stay();
  }
  // 4b. A pending account deletion resumes before any other screen. The Target_Path is not kept: the account is going.
  if (inputs.deletionPending) return goTo(AppPaths.accountDeleting);

  // 5. Onboarding incomplete, or a newer terms or privacy version to accept. While the profile is loading, stay.
  if (inputs.onboardingComplete == null || inputs.legalCurrent == null) return const GuardResult.stay();
  // 4c. Nothing is pending, so the deletion screen has no purpose. Not while still loading (memberships unknown).
  if (path == AppPaths.accountDeleting) {
    return inputs.loading ? const GuardResult.stay() : goTo(AppPaths.root);
  }
  if (!inputs.setupComplete) {
    if (path == AppPaths.onboarding) return const GuardResult.stay();
    if (protected || AppPaths.setup.contains(path) || AppPaths.blocking.contains(path)) {
      return send(AppPaths.onboarding);
    }
    return const GuardResult.stay();
  }

  // Workspace decisions need the Memberships.
  final memberships = inputs.memberships;
  if (memberships == null) return const GuardResult.stay();
  final allowed = inputs.allowedWorkspaces;

  // 6. Setup complete: setup, blocking and root paths resolve to the Target_Path once, else home.
  if (path == AppPaths.root || AppPaths.setup.contains(path) || AppPaths.blocking.contains(path)) {
    final stored = sanitizeTargetPath(inputs.targetPath);
    if (stored != null && _workspaceAccess(stored, allowed) == null) {
      return GuardResult.goAndClear(stored);
    }
    final last = inputs.lastWorkspaceId;
    final home = AppPaths.home(last != null && allowed.contains(last) ? last : inputs.personalWorkspaceId!);
    return inputs.targetPath != null ? GuardResult.goAndClear(home) : goTo(home);
  }

  // 7. Workspace paths: a malformed id is not found, a foreign workspace is no access.
  final denied = _workspaceAccess(path, allowed);
  if (denied != null) return goTo(denied);

  // 8. No redirect.
  return const GuardResult.stay();
}

String? _workspaceAccess(String path, Set<String> allowed) {
  final id = workspaceIdOf(path);
  if (id == null) return null;
  if (!kIdPattern.hasMatch(id)) return AppPaths.notFound;
  if (!allowed.contains(id)) return AppPaths.noAccess;
  return null;
}
