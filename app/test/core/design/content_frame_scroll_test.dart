// The page scrolls from the empty margins beside the centred column, also through the nested navigator of the
// workspace shell, and the navigation panel does not scroll it.
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/widgets/app_scaffold.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  const pageKey = ValueKey('page');
  final items = [
    for (var i = 0; i < 100; i++) SizedBox(height: 50, child: Text('$i')),
  ];
  final pages = <String, Widget>{
    'ListView': ListView(key: pageKey, children: items),
    'SingleChildScrollView': SingleChildScrollView(
      key: pageKey,
      child: Column(children: items),
    ),
  };

  for (final MapEntry(key: name, value: scrollable) in pages.entries) {
    testWidgets('a wheel over the margins scrolls a $name page once per step', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(2000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        testApp(
          AppScaffold(
            maxContentWidth: 1200,
            destinations: const [
              AppDestination(
                icon: Icons.home,
                selectedIcon: Icons.home,
                label: 'a',
              ),
              AppDestination(
                icon: Icons.search,
                selectedIcon: Icons.search,
                label: 'b',
              ),
            ],
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            // The shell route body is a nested navigator whose route has its own primary scroll controller.
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => ContentFrame(maxWidth: 500, child: scrollable),
              ),
            ),
          ),
        ),
      );
      tester.takeException(); // The logo overflows with the test font; unrelated to scrolling.

      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(pageKey),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      final rect = tester.getRect(find.byKey(pageKey));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      Future<void> wheel(double x) async {
        pointer.hover(Offset(x, 200));
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 100)));
        await tester.pump();
      }

      await wheel(rect.left - 100); // Margin of the page frame.
      expect(position.pixels, 100);
      await wheel(1990); // Margin of the shell frame.
      expect(position.pixels, 200);
      await wheel(rect.center.dx); // The column itself.
      expect(position.pixels, 300);
      await wheel(30); // The navigation panel.
      expect(position.pixels, 300);
    });
  }
}
