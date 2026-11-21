import 'package:dwino_ai/features/account/account_auth.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;

class FakeAccountAuth implements AccountAuth {
  @override
  String? email = 'a@b.co';
  @override
  List<String> providerIds;
  DateTime? signedInAt;
  final DateTime Function() clock;
  final calls = <String>[];

  /// Throw `requires-recent-login` once from the next sensitive call.
  bool demandRecentLoginOnce = false;
  FakeAccountAuth({required this.providerIds, required this.signedInAt, required this.clock});
  @override
  Future<DateTime?> lastSignInTime() async => signedInAt;
  void _sensitive(String name) {
    calls.add(name);
    if (demandRecentLoginOnce) {
      demandRecentLoginOnce = false;
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    calls.add('reauth-password');
    signedInAt = clock();
  }

  @override
  Future<void> reauthenticateWithProvider(SignInMethod method) async {
    calls.add('reauth-${method.name}');
    signedInAt = clock();
  }

  @override
  Future<void> linkPassword(String password) async {
    _sensitive('link-password');
    providerIds = [...providerIds, 'password'];
  }

  @override
  Future<void> linkProvider(SignInMethod method) async {
    _sensitive('link-${method.name}');
    providerIds = [...providerIds, method.providerId];
  }

  @override
  Future<void> unlink(String providerId) async {
    _sensitive('unlink-$providerId');
    providerIds = [...providerIds]..remove(providerId);
  }

  @override
  Future<void> verifyBeforeUpdateEmail(String newEmail) async => _sensitive('change-email:$newEmail');
  @override
  Future<void> deleteUser() async => calls.add('delete-user');
  @override
  Future<void> reload() async => calls.add('reload');
}
