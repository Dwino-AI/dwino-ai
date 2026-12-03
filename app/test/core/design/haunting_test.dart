import 'package:dwino_ai/core/design/spooky/haunting_logic.dart';
import 'package:dwino_ai/core/design/spooky/haunting_widgets.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduced = false, ThemeData? theme}) => TranslationProvider(
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced, size: const Size(800, 900)),
    child: MaterialApp(
      theme: theme ?? spookyTheme,
      home: Scaffold(body: HauntingLayer(child: child)),
    ),
  ),
);

void main() {
  group('dread maths', () {
    test('a wrong answer raises the dread, a right answer lowers it, and it stays in 0..1', () {
      expect(hauntingStep(0.35, good: false), greaterThan(0.35));
      expect(hauntingStep(0.35, good: true), lessThan(0.35));
      var d = kHauntingStart;
      for (var i = 0; i < 100; i++) {
        d = hauntingStep(d, good: false);
      }
      expect(d, inInclusiveRange(0.99, 1.0));
      for (var i = 0; i < 100; i++) {
        d = hauntingStep(d, good: true);
      }
      expect(d, inInclusiveRange(0.0, 0.01));
    });

    test('the trail starts at the start level and has one step per answer', () {
      final trail = hauntingTrail([false, true, false]);
      expect(trail, hasLength(4));
      expect(trail.first, kHauntingStart);
      expect(trail[1], hauntingStep(kHauntingStart, good: false));
    });

    test('a full round all wrong is possessed and all right is serene', () {
      expect(hauntingTier(hauntingTrail(List.filled(10, false)).last), HauntingTier.possessed);
      expect(hauntingTier(hauntingTrail(List.filled(10, true)).last), HauntingTier.serene);
      expect(hauntingTier(kHauntingStart), HauntingTier.uneasy);
    });

    test('three wrong answers in a row are enough to be possessed, two are haunted', () {
      expect(hauntingTier(hauntingTrail([false, false]).last), HauntingTier.haunted);
      expect(hauntingTier(hauntingTrail([false, false, false]).last), HauntingTier.possessed);
    });

    test('tier edges', () {
      expect(hauntingTier(0.149), HauntingTier.serene);
      expect(hauntingTier(0.15), HauntingTier.uneasy);
      expect(hauntingTier(0.4), HauntingTier.haunted);
      expect(hauntingTier(0.7), HauntingTier.possessed);
    });
  });

  group('HauntingStage', () {
    for (final reduced in [false, true]) {
      for (final finale in [false, true]) {
        for (final dread in [0.0, 0.1, 0.3, 0.5, 0.8, 1.0]) {
          testWidgets('paints dread $dread, finale $finale, reduced motion $reduced', (tester) async {
            await tester.pumpWidget(
              _host(
                HauntingStage(
                  state: HauntingState(dread: dread, finale: finale),
                  child: const Text('page'),
                ),
                reduced: reduced,
              ),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(seconds: 3));
            expect(tester.takeException(), isNull);
            expect(find.text('page'), findsOneWidget);
          });
        }
      }
    }

    testWidgets('only passes the page through in the standard style', (tester) async {
      await tester.pumpWidget(
        _host(
          HauntingStage(state: const HauntingState(dread: 1, finale: true), child: const Text('page')),
          theme: lightTheme,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('page'), findsOneWidget);
      expect(find.text('Haunting test'), findsNothing);
    });

    testWidgets('idle screens run no animation', (tester) async {
      await tester.pumpWidget(_host(const HauntingStage(state: HauntingState.idle, child: Text('page'))));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the test panel drives the effect', (tester) async {
      await tester.pumpWidget(_host(const HauntingStage(state: HauntingState.idle, child: Text('page'))));
      await tester.tap(find.text('Haunting test'));
      await tester.pump();
      expect(find.textContaining('Real'), findsOneWidget);
      await tester.tap(find.text('Wrong'));
      await tester.pump();
      expect(find.textContaining('Test: haunted'), findsOneWidget);
      await tester.tap(find.text('Results effect'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Replay reveal'), findsOneWidget);
      await tester.tap(find.text('Right'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(find.text('Haunting test'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('meter and verdict', () {
    testWidgets('show the tier name and verdict in the spooky style', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              HauntingMeter(dread: 0.8),
              HauntingVerdict(tier: HauntingTier.possessed),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Possessed'), findsOneWidget);
      expect(find.text('You are possessed'), findsOneWidget);
    });

    testWidgets('show nothing in the standard style', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              HauntingMeter(dread: 0.8),
              HauntingVerdict(tier: HauntingTier.possessed),
            ],
          ),
          theme: lightTheme,
        ),
      );
      expect(find.text('Possessed'), findsNothing);
      expect(find.text('You are possessed'), findsNothing);
    });
  });
}
