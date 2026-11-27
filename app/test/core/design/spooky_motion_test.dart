import 'package:dwino_ai/core/design/spooky/spooky_motion.dart';
import 'package:dwino_ai/core/design/spooky/spooky_nav.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every widget of the spooky style that runs a looping animation, with the size it needs.
final _animated = <String, Widget Function()>{
  'SpookyBackdrop': () => const SpookyBackdrop(child: SizedBox.expand()),
  'SpookyHeading': () => const SpookyHeading('Sessions'),
  'SpookyFab': () => SpookyFab(label: 'New', icon: const Icon(Icons.add), onPressed: () {}),
  'SpookyEmptyState': () => const SpookyEmptyState(icon: Icons.add, message: 'Nothing yet'),
  'SpookyFlame': () => const SpookyFlame(),
  for (final k in SpookyKind.values)
    'SpookyToolChip ${k.name}': () => SpookyToolChip(kind: k, icon: Icons.add, label: k.name, onTap: () {}),
  for (final k in SpookyGlyphKind.values)
    'SpookyNavGlyph ${k.name}': () => IconTheme(
      data: const IconThemeData(size: 24, color: Colors.white),
      child: SpookyNavGlyph(k, active: true),
    ),
  'SpookyPanelScenery': () => const SizedBox(width: 220, height: 400, child: SpookyPanelScenery()),
};

Widget _host(Widget child, {bool reduced = false, bool tickers = true}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduced, size: const Size(800, 900)),
  child: MaterialApp(
    theme: spookyTheme,
    home: Scaffold(
      body: TickerMode(
        enabled: tickers,
        child: Center(child: SizedBox(width: 400, height: 500, child: child)),
      ),
    ),
  ),
);

int _running() => SchedulerBinding.instance.transientCallbackCount;

/// What the app shell itself keeps running (route transition, ink), so the tests count only the decoration.
Future<int> _baseline(WidgetTester tester, {bool tickers = true}) async {
  await tester.pumpWidget(_host(const SizedBox(), tickers: tickers));
  await tester.pump(const Duration(milliseconds: 500));
  return _running();
}

void main() {
  group('flicker', () {
    test('stays between 35 and 100 percent and never jumps by more than 10 percent between frames at 60 fps', () {
      for (final loop in [3.0, 6.0, 12.0, 40.0]) {
        final frames = (loop * 60).round();
        var previous = spookyFlicker(0, loopSeconds: loop);
        for (var i = 1; i <= frames; i++) {
          final value = spookyFlicker(i / frames, loopSeconds: loop);
          expect(value, inInclusiveRange(0.35, 1.0));
          expect((value - previous).abs(), lessThanOrEqualTo(0.1), reason: 'loop $loop s, frame $i');
          previous = value;
        }
      }
    });

    test('the loop closes without a jump', () {
      for (final loop in [3.0, 6.0, 12.0]) {
        expect(spookyFlicker(0, loopSeconds: loop), closeTo(spookyFlicker(1, loopSeconds: loop), 1e-9));
      }
    });

    test('the still glow is steady and at least 70 percent of full', () {
      expect(spookyStillGlow, greaterThanOrEqualTo(0.7));
      expect(spookyStillGlow, lessThanOrEqualTo(1.0));
    });
  });

  for (final entry in _animated.entries) {
    group(entry.key, () {
      testWidgets('animates normally, stands still when motion is reduced, and resumes when it is turned off', (
        tester,
      ) async {
        final base = await _baseline(tester);
        await tester.pumpWidget(_host(entry.value()));
        await tester.pump(const Duration(milliseconds: 500));
        expect(_running(), greaterThan(base), reason: 'running');

        await tester.pumpWidget(_host(entry.value(), reduced: true));
        // The last callback of a stopped ticker is still queued and ends with a following frame.
        await tester.pump(const Duration(milliseconds: 600));
        expect(_running(), base, reason: 'stopped within a frame of reduced motion turning on');

        await tester.pumpWidget(_host(entry.value()));
        await tester.pump(const Duration(milliseconds: 100));
        expect(_running(), greaterThan(base), reason: 'resumed without a restart');
      });

      testWidgets('does not tick while its screen is hidden', (tester) async {
        final base = await _baseline(tester, tickers: false);
        await tester.pumpWidget(_host(entry.value(), tickers: false));
        await tester.pump(const Duration(milliseconds: 500));
        expect(_running(), base);
      });

      testWidgets('releases its controller when removed from the tree', (tester) async {
        final base = await _baseline(tester);
        await tester.pumpWidget(_host(entry.value()));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpWidget(_host(const SizedBox()));
        await tester.pump(const Duration(milliseconds: 600));
        expect(_running(), base);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('static pose brightness', () {
    testWidgets('the heading glow is steady at 70 percent or more of its full glow', (tester) async {
      await tester.pumpWidget(_host(const SpookyHeading('Sessions'), reduced: true));
      await tester.pump(const Duration(seconds: 1));
      final text = tester.widget<Text>(find.text('Sessions'));
      final first = text.style!.shadows!.first;
      // The glow shadow is 0.6 of the colour alpha at full glow.
      expect(first.color.a / 0.6, greaterThanOrEqualTo(0.7));
      await tester.pump(const Duration(seconds: 3));
      expect(tester.widget<Text>(find.text('Sessions')).style!.shadows!.first.color, first.color, reason: 'steady');
    });

    testWidgets('the button glow is steady at 70 percent or more of its full glow', (tester) async {
      await tester.pumpWidget(
        _host(SpookyFab(label: 'New', icon: const Icon(Icons.add), onPressed: () {}), reduced: true),
      );
      await tester.pump(const Duration(seconds: 1));
      double alpha() {
        final box = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).firstWhere((b) {
          final d = b.decoration;
          return d is ShapeDecoration && d.shadows != null && d.shadows!.isNotEmpty;
        });
        return ((box.decoration as ShapeDecoration).shadows!.first.color.a);
      }

      final first = alpha();
      expect(first, greaterThanOrEqualTo(0.7 * 0.55), reason: 'full glow is an alpha of 0.55');
      await tester.pump(const Duration(seconds: 2));
      expect(alpha(), first);
    });
  });
}
