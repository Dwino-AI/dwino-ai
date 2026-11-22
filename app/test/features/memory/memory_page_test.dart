import 'dart:async';

import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/memory/memory_page.dart';
import 'package:dwino_ai/features/workspace/workspace_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

class _Memory implements MemoryRepository {
  final controller = StreamController<StudentMemory?>.broadcast();
  StudentMemory? value;
  int clears = 0;

  @override
  Future<void> clear(String uid) async {
    clears++;
    value = null;
    controller.add(null);
  }

  @override
  Future<StudentMemory?> get(String uid) async => value;
  @override
  Future<void> save(String uid, String text) async {}
  @override
  Stream<StudentMemory?> watch(String uid) async* {
    yield value;
    yield* controller.stream;
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<_Memory> pump(WidgetTester tester, {String? text, double scale = 1}) async {
    final memory = _Memory()..value = text == null ? null : StudentMemory(text: text, updatedAt: DateTime.utc(2026, 3, 4));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('u1'),
          memoryRepositoryProvider.overrideWithValue(memory),
          workspaceProvider('p-u1').overrideWith((ref) => Stream.value(null)),
        ],
        child: testApp(const MemoryPage(workspaceId: 'p-u1'), textScale: scale),
      ),
    );
    await tester.pumpAndSettle();
    return memory;
  }

  testWidgets('shows the memory and clears it after confirmation', (tester) async {
    final memory = await pump(tester, text: 'Level: year 9. Confuses sine and cosine.');
    expect(find.text('Level: year 9. Confuses sine and cosine.'), findsOneWidget);
    expect(find.textContaining('Last updated'), findsOneWidget);
    await tester.tap(find.text('Clear memory'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear').last);
    await tester.pumpAndSettle();
    expect(memory.clears, 1);
    expect(find.text("The tutor hasn't noted anything about you yet."), findsOneWidget);
  });

  testWidgets('an empty memory shows the empty state, also at 200% text', (tester) async {
    await pump(tester, scale: 2);
    expect(find.text("The tutor hasn't noted anything about you yet."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
