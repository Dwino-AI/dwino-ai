// The path table. Pure Dart, shared by the router and the Route_Guard.

abstract final class AppPaths {
  static const root = '/';
  static const signIn = '/sign-in';
  static const verifyEmail = '/verify-email';
  static const onboarding = '/onboarding';
  static const updateRequired = '/update-required';
  static const maintenance = '/maintenance';
  static const unsupportedBrowser = '/unsupported-browser';
  static const noAccess = '/no-access';
  static const notFound = '/not-found';
  static const settings = '/settings';

  /// Progress of a pending account deletion; the guard sends a user with a pending deletion here.
  static const accountDeleting = '/account-deleting';

  static String workspace(String workspaceId) => '/w/$workspaceId';
  static String home(String workspaceId) => '/w/$workspaceId/home';
  static String credits(String workspaceId) => '/w/$workspaceId/credits';
  static String tool(String workspaceId, String tool) => '/w/$workspaceId/tools/$tool';
  static String session(String workspaceId, String sessionId) => '/w/$workspaceId/sessions/$sessionId';

  /// Screens shown for a blocking state.
  static const blocking = {updateRequired, maintenance, unsupportedBrowser};

  /// Reachable in every state (they link back to the home route).
  static const alwaysReachable = {noAccess, notFound};

  /// Setup screens the guard sends users to; after setup they resolve to the Target_Path or home.
  static const setup = {signIn, verifyEmail, onboarding};
}

/// Identifier format of path parameters (Firestore ids that the app creates).
final RegExp kIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Every protected route pattern. A Target_Path must match one of these.
final List<RegExp> kProtectedPatterns = [
  RegExp(r'^/$'),
  RegExp(r'^/w/[^/]+/(home|search|credits)$'),
  RegExp(r'^/w/[^/]+/sessions/[^/]+$'),
  RegExp(r'^/w/[^/]+/tools/(summarize|translate|quiz|game)$'),
  RegExp(r'^/settings(/(inference|models|memory|privacy|account))?$'),
];

bool isProtectedPath(String path) => kProtectedPatterns.any((p) => p.hasMatch(path));

/// The workspace id of a workspace-bound path (`/w/{id}/...`), or null.
String? workspaceIdOf(String path) {
  final segments = path.split('/');
  if (segments.length >= 3 && segments[0].isEmpty && segments[1] == 'w') return segments[2];
  return null;
}

/// The same sub-path under another workspace (used by the workspace switcher). Falls back to that workspace's home.
String switchWorkspacePath(String path, String toWorkspaceId) {
  final id = workspaceIdOf(path);
  if (id == null) return AppPaths.home(toWorkspaceId);
  final rest = path.substring('/w/$id'.length);
  // A session belongs to one workspace, so switching from a session lands on the other workspace's home.
  if (rest.startsWith('/sessions/') || rest.isEmpty) return AppPaths.home(toWorkspaceId);
  return '/w/$toWorkspaceId$rest';
}
