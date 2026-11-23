// Sign-in and email verification at text scale 2.0 (Requirements 1, 37, 39, 41.6). They are Firebase UI screens, so the
// test gives them a fake `FirebaseAuth` and mocked Firebase core; nothing reaches a network.
import 'package:dwino_ai/features/auth/login_page.dart';
import 'package:firebase_auth/firebase_auth.dart' hide EmailAuthProvider;
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

class _App implements FirebaseApp {
  @override
  String get name => '[DEFAULT]';
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _User implements User {
  @override
  String? get email => 'student@example.com';
  @override
  bool get emailVerified => false;
  @override
  List<UserInfo> get providerData => const [];
  @override
  Future<void> reload() async {}
  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {}
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _Auth implements FirebaseAuth {
  final User? user;
  _Auth(this.user);
  @override
  FirebaseApp get app => _App();
  @override
  User? get currentUser => user;
  @override
  Stream<User?> authStateChanges() => Stream.value(user);
  @override
  Stream<User?> userChanges() => Stream.value(user);
  @override
  Stream<User?> idTokenChanges() => Stream.value(user);
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await loadAppFonts();
    await Firebase.initializeApp();
    FirebaseUIAuth.configureProviders([EmailAuthProvider()]);
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    setWindow(tester, const Size(400, 800));
    await tester.pumpWidget(ProviderScope(child: testApp(screen, textScale: 2.0)));
    // The verification screen polls on a timer, so it never settles: let the first frames and animations run.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  List<String> unlabelledControls(WidgetTester tester) {
    final out = <String>[];
    void visit(SemanticsNode node) {
      if (!node.isMergedIntoParent) {
        final data = node.getSemanticsData();
        if (data.hasAction(SemanticsAction.tap) &&
            !data.flagsCollection.isHidden &&
            data.label.trim().isEmpty &&
            data.value.trim().isEmpty &&
            data.tooltip.trim().isEmpty) {
          out.add('${node.id} ${node.rect}');
        }
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    return out;
  }

  for (final (name, build) in <(String, Widget Function())>[
    ('sign-in', () => LoginPage(auth: _Auth(null), showSideWidget: false)),
    ('email verification', () => EmailVerificationPage(auth: _Auth(_User()), showSideWidget: false)),
  ]) {
    testWidgets('$name at text scale 2.0: no overflow, labelled controls, keyboard focus', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await pump(tester, build());
        expect(tester.takeException(), isNull, reason: 'no overflow or error at 200%');
        expect(unlabelledControls(tester), isEmpty, reason: 'controls without a label');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focus = FocusManager.instance.primaryFocus;
        expect(focus, isNotNull);
        expect(focus, isNot(isA<FocusScopeNode>()), reason: 'a control has the focus, not a scope');
      } finally {
        semantics.dispose();
      }
    });
  }
}
