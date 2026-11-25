import 'dart:async';

import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/memory_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/settings/memory_settings.dart';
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
  final saves = <String>[];

  @override
  Future<void> save(String uid, String text) async {
    saves.add(text);
    value = StudentMemory(text: text, updatedAt: DateTime.utc(2026, 3, 5));
    controller.add(value);
  }
  @override
  Stream<StudentMemory?> watch(String uid) async* {
    yield value;
    yield* controller.stream;
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<_Memory> pump(WidgetTester tester, {String? text, double scale = 1}) async {
    final memory = _Memory()
      ..value = text == null ? null : StudentMemory(text: text, updatedAt: DateTime.utc(2026, 3, 4));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('u1'),
          memoryRepositoryProvider.overrideWithValue(memory),
        ],
        child: testApp(const SingleChildScrollView(child: MemorySettings()), textScale: scale),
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
    expect(find.text('Clear memory'), findsNothing);
  });

  testWidgets('the Student edits the memory and saves it', (tester) async {
    final memory = await pump(tester, text: 'Level: year 9.');
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull, reason: 'nothing changed yet');
    await tester.enterText(find.byType(TextField), '  Level: year 10. Likes diagrams.  ');
    await tester.pump();
    expect(find.text('Undo changes'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(memory.saves, ['Level: year 10. Likes diagrams.']);
    expect(find.text('Undo changes'), findsNothing);
  });

  testWidgets('undo changes restores the stored text', (tester) async {
    await pump(tester, text: 'Level: year 9.');
    await tester.enterText(find.byType(TextField), 'Something else');
    await tester.pump();
    await tester.tap(find.text('Undo changes'));
    await tester.pump();
    expect(find.text('Level: year 9.'), findsOneWidget);
  });

  testWidgets('a note over the limit cannot be saved', (tester) async {
    final memory = await pump(tester, text: 'Short.');
    await tester.enterText(find.byType(TextField), 'x' * 2001);
    await tester.pump();
    expect(find.text('Keep it under 2000 characters.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);
    expect(memory.saves, isEmpty);
  });

  testWidgets('an empty memory shows an empty field with a hint, also at 200% text', (tester) async {
    await pump(tester, scale: 2);
    expect(find.text("The tutor hasn't noted anything about you yet."), findsOneWidget);
    expect(find.text('Clear memory'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a newer stored note replaces the field while the Student has not typed', (tester) async {
    final memory = await pump(tester, text: 'Old note.');
    memory.value = const StudentMemory(text: 'Tutor added a note.');
    memory.controller.add(memory.value);
    await tester.pumpAndSettle();
    expect(find.text('Tutor added a note.'), findsOneWidget);
  });
}
