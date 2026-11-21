// Pure rules of the account lifecycle (Requirement 2). No Flutter or Firebase imports.
/// Sensitive operations need a sign-in no older than this (Requirements 2.3, 2.5, 2.6).
const Duration kRecentSignInWindow = Duration(minutes: 5);

/// Whether a sign-in at [authTime] is recent enough at [now]. An unknown time is treated as not recent.
bool isRecentSignIn(DateTime? authTime, DateTime now) {
  if (authTime == null) return false;
  final age = now.difference(authTime);
  // A time in the future (clock skew) counts as just signed in.
  return age <= kRecentSignInWindow;
}

/// The sign-in methods a user can link, in display order.
enum SignInMethod {
  password('password'),
  google('google.com'),
  apple('apple.com');

  final String providerId;
  const SignInMethod(this.providerId);
  static SignInMethod? fromProviderId(String id) {
    for (final m in values) {
      if (m.providerId == id) return m;
    }
    return null;
  }
}

/// The linked methods the app knows, in display order, without duplicates.
List<SignInMethod> linkedMethods(Iterable<String> providerIds) {
  final ids = providerIds.toSet();
  return [
    for (final m in SignInMethod.values)
      if (ids.contains(m.providerId)) m,
  ];
}

/// An unlink is allowed only when the method is linked and another one stays (Requirement 2.4).
bool canUnlink(Iterable<String> providerIds, String providerId) {
  final ids = providerIds.toSet();
  return ids.contains(providerId) && ids.length > 1;
}

/// Minimum length of a password the user sets when linking email and password.
const int kMinPasswordLength = 8;
bool isAcceptablePassword(String value) => value.length >= kMinPasswordLength;
