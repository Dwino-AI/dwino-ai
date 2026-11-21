import 'package:dwino_ai/core/services/sign_out_coordinator.dart';
import 'package:dwino_ai/core/services/user_scoped_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('runs every hook even when one fails and clears only user-scoped keys', () async {
    SharedPreferences.setMockInitialValues({userScopedKey('targetPath'): '/x', 'rc.lastValid': '{}'});
    final prefs = await SharedPreferences.getInstance();
    final hooks = SignOutHooks();
    final ran = <String>[];
    hooks.register(() async => throw StateError('index busy'));
    final remove = hooks.register(() async => ran.add('removed'));
    hooks.register(() async => ran.add('index'));
    remove();
    await SignOutCoordinator(hooks: hooks, prefs: prefs, finalizers: [() async => ran.add('final')]).cleanUp();
    expect(ran, ['index', 'final']);
    expect(prefs.getString(userScopedKey('targetPath')), isNull);
    expect(prefs.getString('rc.lastValid'), '{}');
  });
}
