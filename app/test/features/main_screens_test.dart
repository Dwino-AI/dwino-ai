// The main screens at 200% text scale (Requirements 37, 39, 41.6): no overflow, a label on every control that can be
// tapped, and keyboard focus that moves between controls. Sign-in and email verification are Firebase UI screens bound
// to `FirebaseAuth.instance` and are not covered here (see the task notes).
import 'dart:async';

import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/credits_repository.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/services/connectivity_provider.dart';
import 'package:dwino_ai/core/services/preferences_provider.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/features/credits/credits_page.dart';
import 'package:dwino_ai/features/home/home_page.dart';
import 'package:dwino_ai/features/memory/memory_page.dart';
import 'package:dwino_ai/features/onboarding/onboarding_page.dart';
import 'package:dwino_ai/features/search/search_page.dart';
import 'package:dwino_ai/features/session/session_page.dart';
import 'package:dwino_ai/features/settings/settings_page.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/fake_fetcher.dart';
import '../helpers/config_fixtures.dart';
import '../helpers/fake_config_repository.dart';
import '../helpers/fake_hybrid_bridge.dart';
import '../helpers/fake_session_repository.dart';
import '../helpers/pump_app.dart';

import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';

class _Memory implements MemoryRepository {
  @override
  Future<void> clear(String uid) async {}
  @override
  Future<StudentMemory?> get(String uid) async =>
      StudentMemory(text: 'Level: year 9.', updatedAt: DateTime.utc(2026, 3, 4));
  @override
  Future<void> save(String uid, String text) async {}
  @override
  Stream<StudentMemory?> watch(String uid) =>
      Stream.value(StudentMemory(text: 'Level: year 9.', updatedAt: DateTime.utc(2026, 3, 4)));
}

class _Credits implements CreditsRepository {
  @override
  Future<Page<LedgerEntry>> ledger(String workspaceId, String uid, {PageCursor? after, int? limit}) async => Page(
    items: [
      LedgerEntry(
        id: 'x',
        type: LedgerEntryType.settle,
        amountMicro: -1200000,
        balanceAfterMicro: 3800000,
        reason: LedgerReason.tutorTurn,
        requestId: 'r',
        actorId: 'u1',
        sessionId: 's1',
        createdAt: DateTime.now(),
      ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Requests implements CreditRequestRepository {
  @override
  Stream<CreditRequest?> watch(String workspaceId) => Stream.value(null);
  @override
  Future<CreditRequest?> get(String workspaceId, {bool fromServer = false}) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Space implements FreeSpaceProbe {
  @override
  Future<int?> freeBytes() async => null;
}

void main() {
  setUpAll(loadAppFonts);

  /// Pumps [screen] at 200% text scale in a phone-sized window.
  Future<void> pump(WidgetTester tester, Widget screen, {Size size = const Size(400, 800)}) async {
    setWindow(tester, size);
    SharedPreferences.setMockInitialValues({CreditRequestDialogShown.key: true});
    final prefs = await SharedPreferences.getInstance();
    final repo = FakeSessionRepository()
      ..seed('a', title: 'Fractions and common denominators', updatedAt: DateTime.now())
      ..seed('b', title: 'Newton laws of motion', updatedAt: DateTime.now().subtract(const Duration(days: 2)));
    final store = MemoryModelFileStore();
    final provisioner = ModelProvisioner(store: store, fetcher: FakeFetcher(bytesOf(16)), space: _Space());
    addTearDown(provisioner.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          remoteSettingsServiceProvider.overrideWithValue(
            RemoteSettingsService(
              repository: FakeConfigRepository(),
              store: MemoryLastValidStore(),
              defaults: defaultSettings,
              minFetchInterval: Duration.zero,
            ),
          ),
          currentUidProvider.overrideWithValue('u1'),
          currentProfileProvider.overrideWith((ref) => Stream.value(null)),
          currentConsentsProvider.overrideWith((ref) async => const []),
          onlineProvider.overrideWith((ref) => Stream.value(true)),
          creditBalanceProvider('p-u1')
              .overrideWith((ref) => Stream.value(const CreditBalanceView(availableMicro: 5000000, low: false))),
          workspaceProvider('p-u1').overrideWith((ref) => Stream.value(null)),
          sessionRepositoryProvider.overrideWithValue(repo),
          memoryRepositoryProvider.overrideWithValue(_Memory()),
          creditsRepositoryProvider.overrideWithValue(_Credits()),
          creditRequestRepositoryProvider.overrideWithValue(_Requests()),
          hybridBridgeProvider.overrideWithValue(FakeHybridBridge()),
          hybridStatusProvider.overrideWith((ref) => Stream.value(FakeHybridBridge().status)),
          semanticSearchStatusProvider.overrideWithValue(SemanticStatus.modelMissing),
          modelFileStoreProvider.overrideWith((ref) async => store),
          modelProvisionerProvider.overrideWith((ref) async => provisioner),
          modelPackSpecsProvider.overrideWithValue(const []),
        ],
        child: testApp(screen, textScale: 2.0),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Every node that can be tapped says what it does.
  void expectLabelledControls(WidgetTester tester) {
    final unlabelled = <String>[];
    void visit(SemanticsNode node) {
      if (node.isMergedIntoParent) return; // its label is part of the parent's
      final data = node.getSemanticsData();
      final tappable = data.hasAction(SemanticsAction.tap) && !data.flagsCollection.isHidden;
      if (tappable && data.label.trim().isEmpty && data.value.trim().isEmpty && data.tooltip.trim().isEmpty) {
        unlabelled.add(
          '${node.id} ${node.rect} ${node.getSemanticsData().flagsCollection} actions=${data.actions} children=${node.childrenCount}',
        );
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    expect(unlabelled, isEmpty, reason: 'controls without a label');
  }

  /// Tab moves the focus onto a control, and Tab again moves it on when the screen has more than one.
  Future<void> expectKeyboardFocus(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final first = FocusManager.instance.primaryFocus;
    expect(first, isNotNull);
    expect(first, isNot(isA<FocusScopeNode>()), reason: 'a control has the focus, not a scope');
    final controls = FocusManager.instance.rootScope.traversalDescendants.where(
      (n) => n is! FocusScopeNode && n.canRequestFocus && n.context != null,
    );
    if (controls.length > 1) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNot(same(first)), reason: 'Tab moves on to the next control');
    }
  }

  final screens = <String, Widget Function()>{
    'home': () => const HomePage(workspaceId: 'p-u1'),
    'credits': () => const CreditsPage(workspaceId: 'p-u1'),
    'settings': () => const SettingsPage(),
    'settings: models': () => const SettingsPage(section: 'models'),
    'settings: inference': () => const SettingsPage(section: 'inference'),
    'memory': () => const MemoryPage(workspaceId: 'p-u1'),
    'search': () => const SearchPage(workspaceId: 'p-u1'),
    'onboarding': () => const OnboardingPage(),
  };

  for (final MapEntry(:key, :value) in screens.entries) {
    testWidgets('$key at text scale 2.0: no overflow, labelled controls, keyboard focus', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await pump(tester, value());
        expect(tester.takeException(), isNull, reason: 'no overflow or error at 200%');
        expectLabelledControls(tester);
        await expectKeyboardFocus(tester);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('the home list stays readable on a wide window at 200% too', (tester) async {
    await pump(tester, const HomePage(workspaceId: 'p-u1'), size: const Size(1200, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('Fractions and common denominators'), findsOneWidget);
  });

  testWidgets('the session screen shows its lease banner and the paying workspace at 200%', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await pump(tester, const SessionPage(workspaceId: 'p-u1', sessionId: 'a', boardArea: SizedBox.expand()));
      expect(tester.takeException(), isNull);
      expectLabelledControls(tester);
    } finally {
      semantics.dispose();
    }
  });
}
