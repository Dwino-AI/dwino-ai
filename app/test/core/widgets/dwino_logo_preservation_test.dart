// Preservation (spec: startup-loading-and-browser-capability-rework, task 2, Requirement 3.1).
// `DwinoLogo` on a screen with a Material ancestor renders as before and, on web, navigates to `/` when tapped.
// No golden image: the logo artwork is still being edited, so the test pins structure and behavior instead.
import 'package:dwino_ai/core/widgets/dwino_ai_logo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Widget _app({required Widget logo, String initial = '/start'}) => MaterialApp.router(
  routerConfig: GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home-page'))),
      GoRoute(path: '/start', builder: (_, _) => Scaffold(body: Center(child: logo))),
    ],
  ),
);

void main() {
  testWidgets('inside a Scaffold it renders the wordmark with an InkWell and reports no error', (tester) async {
    await tester.pumpWidget(_app(logo: const DwinoLogo()));
    await tester.pump();
    expect(find.text('wino AI'), findsOneWidget);
    expect(find.descendant(of: find.byType(DwinoLogo), matching: find.byType(InkWell)), findsOneWidget);
    expect(find.byType(Row), findsWidgets);
  });

  testWidgets('symbolOnly hides the wordmark', (tester) async {
    await tester.pumpWidget(_app(logo: const DwinoLogo(symbolOnly: true)));
    await tester.pump();
    expect(find.text('wino AI'), findsNothing);
  });

  testWidgets('scale changes the wordmark size', (tester) async {
    await tester.pumpWidget(_app(logo: const DwinoLogo(scale: 2)));
    await tester.pump();
    final style = tester.widget<Text>(find.text('wino AI')).style!;
    expect(style.fontSize, closeTo(22 * 2 * 0.98, 1e-9));
    expect(style.fontWeight, FontWeight.w500);
  });

  testWidgets('a tap navigates to / on web and does nothing on native', (tester) async {
    await tester.pumpWidget(_app(logo: const DwinoLogo()));
    await tester.pump();
    await tester.tap(find.byType(DwinoLogo));
    await tester.pumpAndSettle();
    expect(find.text('home-page'), kIsWeb ? findsOneWidget : findsNothing);
  });

  testWidgets('navigateHomeOnWeb false never navigates', (tester) async {
    await tester.pumpWidget(_app(logo: const DwinoLogo(navigateHomeOnWeb: false)));
    await tester.pump();
    await tester.tap(find.byType(DwinoLogo));
    await tester.pumpAndSettle();
    expect(find.text('home-page'), findsNothing);
  });
}
