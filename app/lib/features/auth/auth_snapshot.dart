import 'package:firebase_auth/firebase_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/auth/auth_snapshot.g.dart';

enum AuthState { unknown, signedOut, signedIn }

/// Immutable view of the Firebase Auth user that the Route_Guard and screens read.
class AuthSnapshot {
  final AuthState state;
  final String? uid;
  final String? email;
  final bool emailVerified;
  final List<String> providerIds;

  const AuthSnapshot({
    required this.state,
    this.uid,
    this.email,
    this.emailVerified = false,
    this.providerIds = const [],
  });

  const AuthSnapshot.unknown() : this(state: AuthState.unknown);
  const AuthSnapshot.signedOut() : this(state: AuthState.signedOut);

  factory AuthSnapshot.fromUser(User? user) {
    if (user == null) return const AuthSnapshot.signedOut();
    return AuthSnapshot(
      state: AuthState.signedIn,
      uid: user.uid,
      email: user.email,
      emailVerified: user.emailVerified,
      providerIds: [for (final info in user.providerData) info.providerId],
    );
  }

  bool get isSignedIn => state == AuthState.signedIn;

  /// Google and Apple identities count as verified; email and password accounts need the verification link.
  bool get isVerified {
    if (!isSignedIn) return false;
    final usesPassword = providerIds.contains('password');
    return !usesPassword || emailVerified;
  }
}

@Riverpod(keepAlive: true)
Stream<AuthSnapshot> authSnapshot(Ref ref) {
  return FirebaseAuth.instance.userChanges().map(AuthSnapshot.fromUser);
}
