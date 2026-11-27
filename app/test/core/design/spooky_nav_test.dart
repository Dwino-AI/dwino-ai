import 'package:dwino_ai/core/design/spooky/spooky_nav.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/app_scaffold.dart';
import 'package:dwino_ai/features/companion/companion_widgets.dart' show CompanionToolsBar;
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

const _kinds = [SpookyGlyphKind.house, SpookyGlyphKind.eye, SpookyGlyphKind.flame, SpookyGlyphKind.flask];

const _wide = Size(1000, 900);
const _folded = Size(700, 900);
const _compact = Size(390, 800);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required Size size,
  required bool reduced,
  ThemeData? theme,
  double textScale = 1.0,
}) async {
  setWindow(tester, size);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme ?? spookyTheme,
        locale: const Locale('en'),
        supportedLocales: AppLocaleUtils.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: reduced),
          child: app!,
        ),
        home: home,
      ),
    ),
  );
  // The spooky style animates for ever, so it never settles; one second finishes every size transition.
  await tester.pump(const Duration(seconds: 1));
}

AppScaffold _scaffold({int selected = 1}) => AppScaffold(
  destinations: [
    for (final (i, k) in _kinds.indexed)
      AppDestination(icon: Icons.circle_outlined, selectedIcon: Icons.circle, label: 'Item $i', spookyGlyph: k),
  ],
  selectedIndex: selected,
  onDestinationSelected: (_) {},
  body: const SizedBox.expand(),
);

Finder get _scenery => find.byType(SpookyPanelScenery);

/// What the scenery paints: nothing is drawn when it has no room.
Finder get _sceneryPaint => find.descendant(of: _scenery, matching: find.byType(CustomPaint));

/// The backdrop's own painter (the one that draws the cobweb).
dynamic _backdropPainter(WidgetTester tester) {
  final paints = tester.widgetList<CustomPaint>(
    find.descendant(of: find.byType(SpookyBackdrop), matching: find.byType(CustomPaint)),
  );
  return paints.map((p) => p.painter).firstWhere((p) => p.runtimeType.toString() == '_MistPainter');
}

void main() {
  setUpAll(loadAppFonts);

  for (final reduced in [false, true]) {
    group('spooky navigation (${reduced ? 'reduced motion' : 'normal'})', () {
      testWidgets('the panel shows four glyphs, only the current one active, and the scenery', (tester) async {
        await _pump(tester, _scaffold(), size: _wide, reduced: reduced);
        expect(tester.takeException(), isNull);

        final glyphs = tester.widgetList<SpookyNavGlyph>(find.byType(SpookyNavGlyph)).toList();
        expect(glyphs.map((g) => g.kind), _kinds);
        expect(glyphs.where((g) => g.active).map((g) => g.kind), [SpookyGlyphKind.eye]);
        expect(_scenery, findsOneWidget);
        expect(_sceneryPaint, findsOneWidget);

        // The standard style keeps its own icons and draws none of this.
        await _pump(tester, _scaffold(), size: _wide, reduced: reduced, theme: lightTheme);
        expect(find.byType(SpookyNavGlyph), findsNothing);
        expect(_scenery, findsNothing);
        expect(find.byIcon(Icons.circle), findsOneWidget);
      });

      testWidgets('the bottom bar shows the glyphs with the current one active', (tester) async {
        await _pump(tester, _scaffold(selected: 2), size: _compact, reduced: reduced);
        expect(tester.takeException(), isNull);
        final glyphs = tester.widgetList<SpookyNavGlyph>(find.byType(SpookyNavGlyph)).toList();
        expect(glyphs.map((g) => g.kind), _kinds);
        expect(glyphs.where((g) => g.active).map((g) => g.kind), [SpookyGlyphKind.flame]);
        expect(_scenery, findsNothing);
      });

      testWidgets('the scenery is hidden under 90 px of free height and shown from 90', (tester) async {
        // Four items, the header and the paddings use 280 px; the rest is free.
        await _pump(tester, _scaffold(), size: const Size(1000, 360), reduced: reduced);
        expect(tester.takeException(), isNull);
        expect(_scenery, findsNothing);
        expect(find.text('Item 0'), findsOneWidget);

        await _pump(tester, _scaffold(), size: const Size(1000, 370), reduced: reduced);
        expect(_scenery, findsOneWidget);

        // The scenery itself paints nothing in a box that is too small, and is not wider than the folded panel needs.
        await _pump(
          tester,
          const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 200, height: 80, child: SpookyPanelScenery()),
          ),
          size: _wide,
          reduced: reduced,
        );
        expect(_sceneryPaint, findsNothing);
        await _pump(
          tester,
          const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 50, height: 300, child: SpookyPanelScenery()),
          ),
          size: _wide,
          reduced: reduced,
        );
        expect(_sceneryPaint, findsNothing);
        await _pump(
          tester,
          const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 200, height: 90, child: SpookyPanelScenery()),
          ),
          size: _wide,
          reduced: reduced,
        );
        expect(_sceneryPaint, findsOneWidget);
      });

      testWidgets('the folded panel draws the reduced scene', (tester) async {
        await _pump(tester, _scaffold(), size: _folded, reduced: reduced);
        expect(tester.takeException(), isNull);
        expect(find.text('Item 0'), findsNothing);
        expect(_scenery, findsOneWidget);
        expect(_sceneryPaint, findsOneWidget);
        expect(tester.getSize(_scenery).width, inInclusiveRange(spookySceneryMinWidth, 72));
      });

      testWidgets('the scenery has no semantics nodes', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, _scaffold(), size: _wide, reduced: reduced);
        final area = tester.getRect(_scenery);
        final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
        final inside = <SemanticsNode>[];
        void visit(SemanticsNode node, Matrix4 parent) {
          final toRoot = node.transform == null ? parent : parent * node.transform!;
          final rect = MatrixUtils.transformRect(toRoot, node.rect);
          final data = node.getSemanticsData();
          final speaks = data.label.isNotEmpty || data.hasAction(SemanticsAction.tap);
          if (speaks && area.contains(rect.center)) inside.add(node);
          node.visitChildren((c) {
            visit(c, toRoot);
            return true;
          });
        }

        visit(owner.rootSemanticsNode!, Matrix4.identity());
        expect(inside, isEmpty);
        expect(find.ancestor(of: _sceneryPaint, matching: find.byType(ExcludeSemantics)), findsWidgets);
        // The items keep their labels; the glyphs inside them are decoration.
        for (var i = 0; i < _kinds.length; i++) {
          expect(find.bySemanticsLabel('Item $i'), findsOneWidget);
        }
        expect(
          find.descendant(of: find.byType(SpookyNavGlyph), matching: find.byType(ExcludeSemantics)),
          findsNWidgets(_kinds.length),
        );
        handle.dispose();
      });

      testWidgets('the scenery ignores pointers', (tester) async {
        var taps = 0;
        await _pump(
          tester,
          Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++),
              ),
              const Positioned(left: 0, top: 0, width: 220, height: 400, child: SpookyPanelScenery()),
            ],
          ),
          size: _wide,
          reduced: reduced,
        );
        expect(
          tester.widget<IgnorePointer>(find.descendant(of: _scenery, matching: find.byType(IgnorePointer))).ignoring,
          isTrue,
        );
        await tester.tapAt(const Offset(110, 200));
        expect(taps, 1);
      });

      testWidgets('the cobweb is smaller on a compact window and follows the window class', (tester) async {
        const backdrop = SpookyBackdrop(child: SizedBox.expand());
        await _pump(
          tester,
          const Scaffold(body: backdrop),
          size: _compact,
          reduced: reduced,
        );
        expect(tester.takeException(), isNull);
        expect(_backdropPainter(tester).compact, isTrue);
        await _pump(
          tester,
          const Scaffold(body: backdrop),
          size: _wide,
          reduced: reduced,
        );
        expect(_backdropPainter(tester).compact, isFalse);
      });

      testWidgets('tool chips are smaller on a compact window and keep a 48 px touch target', (tester) async {
        final chips = find.byType(SpookyToolChip);
        Future<List<Size>> sizes(Size window) async {
          await _pump(
            tester,
            Scaffold(body: CompanionToolsBar(onOpen: (_) {})),
            size: window,
            reduced: reduced,
          );
          expect(tester.takeException(), isNull);
          expect(chips, findsNWidgets(4));
          return [for (var i = 0; i < 4; i++) tester.getSize(chips.at(i))];
        }

        final compact = await sizes(_compact);
        final large = await sizes(_wide);
        for (var i = 0; i < 4; i++) {
          expect(compact[i].width, lessThan(large[i].width), reason: 'chip $i');
          expect(compact[i].height, lessThan(large[i].height), reason: 'chip $i');
        }
        for (final s in [...compact, ...large]) {
          expect(s.width, greaterThanOrEqualTo(DwinoLayout.minTarget));
          expect(s.height, greaterThanOrEqualTo(DwinoLayout.minTarget));
        }
      });

      testWidgets('navigation targets are at least 48 px', (tester) async {
        Future<void> check(Size window, Type target) async {
          await _pump(tester, _scaffold(), size: window, reduced: reduced);
          expect(tester.takeException(), isNull);
          final targets = find.byType(target);
          expect(targets, findsNWidgets(_kinds.length));
          for (var i = 0; i < _kinds.length; i++) {
            final s = tester.getSize(targets.at(i));
            expect(s.height, greaterThanOrEqualTo(DwinoLayout.minTarget), reason: '$target $i at $window');
            expect(s.width, greaterThanOrEqualTo(DwinoLayout.minTarget), reason: '$target $i at $window');
          }
        }

        await check(_wide, NavigationItem);
        await check(_folded, NavigationItem);
        await check(_compact, NavigationDestination);
      });

      for (final window in [_compact, _wide]) {
        testWidgets('tool chips have equal heights and aligned labels at text scale 2.0 (${window.width.toInt()} px)', (
          tester,
        ) async {
          await _pump(
            tester,
            Scaffold(
              body: SingleChildScrollView(child: CompanionToolsBar(onOpen: (_) {})),
            ),
            size: window,
            reduced: reduced,
            textScale: 2.0,
          );
          expect(tester.takeException(), isNull);
          final chips = find.byType(SpookyToolChip);
          expect(chips, findsNWidgets(4));
          final heights = {for (var i = 0; i < 4; i++) tester.getSize(chips.at(i)).height};
          expect(heights, hasLength(1));
          // The label sits at the same distance from the top of its chip, whichever creature it is.
          final offsets = {
            for (var i = 0; i < 4; i++)
              (tester.getTopLeft(find.descendant(of: chips.at(i), matching: find.byType(Text)).first).dy -
                      tester.getTopLeft(chips.at(i)).dy)
                  .toStringAsFixed(2),
          };
          expect(offsets, hasLength(1));
        });
      }
    });
  }
}
