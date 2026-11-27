import 'dart:async';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/profile_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A profile repository that emits what a test tells it to, and records the look writes.
class _Profiles implements ProfileRepository {
  final _changes = StreamController<(String, Versioned<UserProfile>?)>.broadcast();
  final current = <String, Versioned<UserProfile>?>{};
  final styleWrites = <(String, UiStyle)>[];
  final otherUpdates = <Map<String, Object?>>[];

  /// What a look write does: completes, fails, or never completes (an offline queued write).
  Future<void> Function() onWrite = () async {};

  void emit(String uid, {UiStyle? style, bool exists = true}) {
    final value = exists ? Current(UserProfile(uid: uid, displayName: 'Ada', uiStyle: style)) : null;
    current[uid] = value;
    _changes.add((uid, value));
  }

  @override
  Stream<Versioned<UserProfile>?> watch(String uid) => Stream.multi((c) {
    c.add(current[uid]);
    final sub = _changes.stream.where((e) => e.$1 == uid).listen((e) => c.add(e.$2));
    c.onCancel = sub.cancel;
  });

  @override
  Future<void> updateUiStyle(String uid, UiStyle style) {
    styleWrites.add((uid, style));
    return onWrite();
  }

  @override
  Future<void> update(
    String uid, {
    String? displayName,
    dynamic avatar,
    int? birthYear,
    int? birthMonth,
    String? locale,
    InferencePreference? inferencePreference,
    UiStyle? uiStyle,
    bool? onboardingComplete,
    String? lastActiveWorkspaceId,
  }) async => otherUpdates.add({'uid': uid, 'uiStyle': uiStyle});

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late SharedPreferences prefs;
  late _Profiles profiles;
  late StreamController<AuthSnapshot> auth;
  late ProviderContainer container;

  Future<void> make({String? stored}) async {
    SharedPreferences.setMockInitialValues({'uiStyle': ?stored});
    prefs = await SharedPreferences.getInstance();
    profiles = _Profiles();
    auth = StreamController<AuthSnapshot>.broadcast();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileRepositoryProvider.overrideWithValue(profiles),
        authSnapshotProvider.overrideWith((ref) async* {
          yield const AuthSnapshot.signedOut();
          yield* auth.stream;
        }),
      ],
    );
    addTearDown(() {
      container.dispose();
      auth.close();
    });
    // Keep the provider alive, as the app root does.
    container.listen(uiStyleChoiceProvider, (_, _) {});
    await _settle();
  }

  Future<void> signIn(String uid) async {
    auth.add(AuthSnapshot(state: AuthState.signedIn, uid: uid, emailVerified: true));
    await _settle();
  }

  Future<void> signOut() async {
    auth.add(const AuthSnapshot.signedOut());
    await _settle();
  }

  UiStyle style() => container.read(uiStyleChoiceProvider);

  group('device copy', () {
    test('defaults to Standard and reads each stored value', () async {
      await make();
      expect(style(), UiStyle.standard);
      await make(stored: 'spooky');
      expect(style(), UiStyle.spooky);
      await make(stored: 'standard');
      expect(style(), UiStyle.standard);
    });

    test('an unknown or empty stored value falls back to Standard without an error', () async {
      for (final bad in ['neon', '', 'Spooky']) {
        await make(stored: bad);
        expect(style(), UiStyle.standard, reason: bad);
        expect(container.read(uiStyleSaveFailuresProvider), 0);
      }
    });

    test('each style is saved under the key uiStyle, which is not user-scoped', () async {
      for (final s in UiStyle.values) {
        // Start from the other style, so the change is a real one.
        await make(stored: s == UiStyle.standard ? 'spooky' : 'standard');
        container.read(uiStyleChoiceProvider.notifier).set(s);
        await _settle();
        expect(prefs.getString('uiStyle'), s.wire);
        expect(style(), s);
      }
      expect(UiStyleChoice.key.startsWith('user.'), isFalse);
    });

    test('signed out, a change is saved on the device only', () async {
      await make();
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      await _settle();
      expect(prefs.getString('uiStyle'), 'spooky');
      expect(profiles.styleWrites, isEmpty);
    });
  });

  group('the profile is the source of truth while signed in', () {
    test('a profile style wins on sign-in and replaces the device copy', () async {
      await make(stored: 'standard');
      profiles.emit('u1', style: UiStyle.spooky);
      await signIn('u1');
      expect(style(), UiStyle.spooky);
      expect(prefs.getString('uiStyle'), 'spooky');
    });

    test('a profile without a style means Standard, resets the device copy and writes nothing', () async {
      await make(stored: 'spooky');
      profiles.emit('u1', style: null);
      await signIn('u1');
      expect(style(), UiStyle.standard);
      expect(prefs.getString('uiStyle'), 'standard');
      expect(profiles.styleWrites, isEmpty);
      expect(profiles.otherUpdates, isEmpty);
      expect(container.read(uiStyleSaveFailuresProvider), 0);
    });

    test('with no profile document yet (onboarding) the look is Standard even if the device copy is spooky', () async {
      await make(stored: 'spooky');
      profiles.emit('u1', exists: false);
      await signIn('u1');
      expect(style(), UiStyle.standard);
      expect(prefs.getString('uiStyle'), 'standard');
      expect(container.read(pendingUiStyleProvider), UiStyle.standard);
      expect(profiles.styleWrites, isEmpty);
    });

    test('user B after user A gets the look of their own profile, never A\'s', () async {
      await make();
      profiles.emit('a', style: UiStyle.spooky);
      profiles.emit('b', style: null);
      await signIn('a');
      expect(style(), UiStyle.spooky);
      await signOut();
      // Signed out, the device copy of the last user applies (screens before sign-in).
      expect(style(), UiStyle.spooky);
      await signIn('b');
      expect(style(), UiStyle.standard);
      expect(prefs.getString('uiStyle'), 'standard');
    });

    test('signing out keeps the device copy', () async {
      await make();
      profiles.emit('u1', style: UiStyle.spooky);
      await signIn('u1');
      await signOut();
      expect(prefs.getString('uiStyle'), 'spooky');
      expect(style(), UiStyle.spooky);
    });
  });

  group('changing the look', () {
    test('while signed in with a profile it applies at once and writes both copies', () async {
      await make();
      profiles.emit('u1', style: UiStyle.standard);
      await signIn('u1');
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      expect(style(), UiStyle.spooky, reason: 'applied before anything is awaited');
      await _settle();
      expect(prefs.getString('uiStyle'), 'spooky');
      expect(profiles.styleWrites, [('u1', UiStyle.spooky)]);
    });

    test('before the profile exists the choice is kept for onboarding and not written to the profile', () async {
      await make();
      profiles.emit('u1', exists: false);
      await signIn('u1');
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      await _settle();
      expect(style(), UiStyle.spooky);
      expect(container.read(pendingUiStyleProvider), UiStyle.spooky);
      expect(prefs.getString(PendingUiStyle.keyFor('u1')), 'spooky');
      expect(prefs.getString('uiStyle'), 'spooky');
      expect(profiles.styleWrites, isEmpty);
      // Clearing it (after onboarding wrote it with the profile) forgets the pending value.
      container.read(pendingUiStyleProvider.notifier).clear();
      await _settle();
      expect(prefs.getString(PendingUiStyle.keyFor('u1')), isNull);
    });

    test('the brightness is never written to the profile', () async {
      await make();
      profiles.emit('u1', style: UiStyle.standard);
      await signIn('u1');
      await container.read(themeChoiceProvider.notifier).set(ThemePreference.light);
      await _settle();
      expect(profiles.styleWrites, isEmpty);
      expect(profiles.otherUpdates, isEmpty);
      expect(prefs.getString('themePreference'), 'light');
    });
  });

  group('saving can fail', () {
    test('a rejected profile write keeps the look applied, logs and reports once', () async {
      await make();
      profiles.emit('u1', style: UiStyle.standard);
      await signIn('u1');
      profiles.onWrite = () async => throw StateError('permission-denied');
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      await _settle();
      expect(style(), UiStyle.spooky);
      expect(container.read(uiStyleSaveFailuresProvider), 1);
      // The snapshot goes back to the old value after the rejection; the look the user picked stays.
      profiles.emit('u1', style: UiStyle.standard);
      await _settle();
      expect(style(), UiStyle.spooky);
    });

    test('a write that is only queued (offline, never acknowledged) is not a failure and blocks nothing', () async {
      await make();
      profiles.emit('u1', style: UiStyle.standard);
      await signIn('u1');
      final never = Completer<void>();
      profiles.onWrite = () => never.future;
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      await _settle();
      expect(style(), UiStyle.spooky);
      expect(container.read(uiStyleSaveFailuresProvider), 0);
      expect(prefs.getString('uiStyle'), 'spooky');
    });

    test('once a write succeeds, a change made on another device applies again', () async {
      await make();
      profiles.emit('u1', style: UiStyle.standard);
      await signIn('u1');
      container.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky);
      await _settle();
      // The snapshot of the own write, then the change from the other device.
      profiles.emit('u1', style: UiStyle.spooky);
      await _settle();
      profiles.emit('u1', style: UiStyle.standard);
      await _settle();
      expect(style(), UiStyle.standard);
    });
  });
}
