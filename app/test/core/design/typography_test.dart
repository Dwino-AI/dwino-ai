import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

const _plain = 'GoogleSansFlex';
const _gothic = 'GrenzeGotisch';

/// The weight steps of 100 from 100 to 900, from the variation axis when there is one.
int _weight(TextStyle s) {
  final axis = s.fontVariations?.where((v) => v.axis == 'wght').firstOrNull;
  return axis?.value.round() ?? s.fontWeight!.value;
}

void main() {
  setUpAll(loadAppFonts);

  final standard = lightTheme.textTheme;
  final spooky = spookyTheme.textTheme;

  final gothicRoles = <String, TextStyle? Function(TextTheme)>{
    'displayLarge': (t) => t.displayLarge,
    'displayMedium': (t) => t.displayMedium,
    'headlineLarge': (t) => t.headlineLarge,
    'headlineMedium': (t) => t.headlineMedium,
    'headlineSmall': (t) => t.headlineSmall,
    'titleLarge': (t) => t.titleLarge,
    'titleMedium': (t) => t.titleMedium,
    'titleSmall': (t) => t.titleSmall,
    'labelLarge': (t) => t.labelLarge,
    'labelMedium': (t) => t.labelMedium,
    'labelSmall': (t) => t.labelSmall,
  };
  final plainRoles = <String, TextStyle? Function(TextTheme)>{
    'bodyLarge': (t) => t.bodyLarge,
    'bodyMedium': (t) => t.bodyMedium,
    'bodySmall': (t) => t.bodySmall,
  };

  group('spooky text theme', () {
    for (final e in gothicRoles.entries) {
      test('${e.key} is gothic, 2 to 8 px larger and at least one weight step heavier than the standard role', () {
        final s = e.value(spooky)!;
        final base = e.value(standard)!;
        expect(s.fontFamily, _gothic);
        expect(s.fontFamilyFallback, contains(_plain), reason: 'a glyph the gothic face lacks falls back');
        // The standard theme leaves headlineSmall to the Material 3 default (24 px, regular weight).
        final baseSize = base.fontSize ?? 24;
        final baseWeight = base.fontWeight == null ? 400 : _weight(base);
        final delta = s.fontSize! - baseSize;
        expect(delta, inInclusiveRange(2, 8), reason: '${e.key} is ${s.fontSize} against $baseSize');
        expect(_weight(s) - baseWeight, greaterThanOrEqualTo(100));
        expect(_weight(s), lessThanOrEqualTo(900));
      });
    }

    for (final e in plainRoles.entries) {
      test('${e.key} keeps the plain face at no less than the standard size', () {
        final s = e.value(spooky)!;
        final base = e.value(standard)!;
        expect(s.fontFamily, _plain);
        expect(s.fontSize, greaterThanOrEqualTo(base.fontSize!));
      });
    }

    test('the standard text theme is untouched and fully plain', () {
      for (final role in [...gothicRoles.values, ...plainRoles.values]) {
        final family = role(standard)!.fontFamily;
        expect(family, anyOf(_plain, isNull), reason: 'standard text never uses the gothic face');
      }
    });
  });

  group('list rows and long text', () {
    test('the spooky list tile has a gothic title and a plain subtitle; the standard one has no override', () {
      final tile = spookyTheme.listTileTheme;
      expect(tile.titleTextStyle!.fontFamily, _gothic);
      expect(tile.subtitleTextStyle!.fontFamily, _plain);
      expect(lightTheme.listTileTheme.titleTextStyle, isNull);
      expect(lightTheme.listTileTheme.subtitleTextStyle, isNull);
    });

    test('emphasised long text and amounts use the plain face in both styles and match the standard look', () {
      for (final theme in [lightTheme, darkTheme, spookyTheme]) {
        final tokens = theme.extension<DwinoTokens>()!;
        expect(tokens.emphasis.fontFamily, _plain);
        expect(tokens.emphasisSmall.fontFamily, _plain);
        expect(tokens.numeric.fontFamily, _plain);
        expect(tokens.emphasis.fontSize, 17);
        expect(tokens.emphasisSmall.fontSize, 15);
      }
    });

    testWidgets('a row title is gothic and its subtitle is plain; a button label is gothic', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: spookyTheme,
          home: Scaffold(
            body: Column(
              children: [
                const ListTile(title: Text('Session title'), subtitle: Text('Yesterday 10:00')),
                FilledButton(onPressed: () {}, child: const Text('Go')),
                const Text('Body text'),
              ],
            ),
          ),
        ),
      );
      TextStyle styleOf(String text) => DefaultTextStyle.of(tester.element(find.text(text))).style;
      expect(styleOf('Session title').fontFamily, _gothic);
      expect(styleOf('Yesterday 10:00').fontFamily, _plain);
      expect(styleOf('Body text').fontFamily, _plain);
      final button = tester.widget<Text>(find.text('Go'));
      final resolved = button.style ?? styleOf('Go');
      expect(resolved.fontFamily, _gothic);
    });
  });
}
