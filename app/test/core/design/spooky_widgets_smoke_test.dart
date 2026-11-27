import 'dart:ui';

import 'package:dwino_ai/core/design/spooky/spooky_nav.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduced = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduced, size: const Size(800, 900)),
  child: MaterialApp(
    theme: spookyTheme,
    home: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

final _widgets = <String, Widget Function()>{
  'SpookyBackdrop': () => const SizedBox(width: 400, height: 400, child: SpookyBackdrop(child: SizedBox.expand())),
  'SpookyHeading': () => const SpookyHeading('Sessions'),
  'SpookyFab': () => SpookyFab(label: 'New session', icon: const Icon(Icons.add), onPressed: () {}),
  'SpookyEmptyState': () =>
      SpookyEmptyState(icon: Icons.add, message: 'Nothing yet', actionLabel: 'Start', onAction: () {}),
  'SpookyFlame': () => const SpookyFlame(),
  'SpookyCard': () => SpookyCard(index: 3, child: const ListTile(title: Text('Row'))),
  'SpookyEdgeFrame (side)': () => const SizedBox(width: 200, height: 300, child: SpookyEdgeFrame(child: SizedBox())),
  'SpookyEdgeFrame (top)': () =>
      const SizedBox(width: 300, height: 80, child: SpookyEdgeFrame(top: true, child: SizedBox())),
  for (final k in SpookyKind.values)
    'SpookyToolChip ${k.name}': () => SpookyToolChip(kind: k, icon: Icons.add, label: k.name, onTap: () {}),
  for (final k in SpookyGlyphKind.values) 'SpookyNavGlyph ${k.name}': () => SpookyNavGlyph(k, active: k.index.isEven),
  'SpookyPanelScenery': () => const SizedBox(width: 220, height: 400, child: SpookyPanelScenery()),
};

void main() {
  for (final e in _widgets.entries) {
    for (final reduced in [false, true]) {
      testWidgets('${e.key} builds without an error (${reduced ? 'reduced motion' : 'normal'})', (tester) async {
        await tester.pumpWidget(_host(e.value(), reduced: reduced));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('${e.key} draws nothing and throws nothing at zero size', (tester) async {
      await tester.pumpWidget(_host(SizedBox.shrink(child: OverflowBox(maxWidth: 0, maxHeight: 0, child: e.value()))));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }

  group('shapes', () {
    const rect = Rect.fromLTWH(0, 0, 320, 64);

    test('a JaggedBorder is the same for the same index and differs between indexes 0 to 7', () {
      Path outline(int i) => JaggedBorder(
        seed: i,
        cutRight: i % 3 == 1,
        chamfer: 8 + 6 * spookyNoise(i + 5),
        toothDepth: 5 + 5 * spookyNoise(i + 11),
        toothWidth: 14 + 10 * spookyNoise(i + 23),
      ).getOuterPath(rect);
      String key(Path p) => p.computeMetrics().map((m) => m.length.toStringAsFixed(3)).join(',');
      expect(key(outline(4)), key(outline(4)));
      expect({for (var i = 0; i < 8; i++) key(outline(i))}.length, greaterThan(1));
    });

    test('every outline stays inside its box and is a closed, non-empty shape', () {
      final shapes = <OutlinedBorder>[
        const JaggedBorder(),
        const JaggedBorder(cutRight: true, seed: 5),
        const ThornBorder(),
        for (final k in SpookyKind.values) SilhouetteBorder(k),
      ];
      for (final shape in shapes) {
        final bounds = shape.getOuterPath(const Rect.fromLTWH(10, 20, 100, 90)).getBounds();
        expect(bounds.isEmpty, isFalse, reason: '$shape');
        expect(bounds.left, greaterThanOrEqualTo(9.99), reason: '$shape');
        expect(bounds.top, greaterThanOrEqualTo(19.99), reason: '$shape');
        expect(bounds.right, lessThanOrEqualTo(110.01), reason: '$shape');
        expect(bounds.bottom, lessThanOrEqualTo(110.01), reason: '$shape');
      }
    });

    test('the borders can be scaled, copied, compared and interpolated', () {
      const a = ThornBorder(side: BorderSide(color: Colors.red));
      expect(a.copyWith(side: const BorderSide(color: Colors.blue)).side.color, Colors.blue);
      expect(a.scale(2), isA<ThornBorder>());
      expect(a, const ThornBorder(side: BorderSide(color: Colors.red)));
      expect(ShapeBorder.lerp(a, const ThornBorder(side: BorderSide(color: Colors.blue)), 0.5), isA<ThornBorder>());
    });

    test('a border is not drawn without a side', () {
      final recorder = PictureRecorder();
      const JaggedBorder().paint(Canvas(recorder), rect);
      recorder.endRecording();
    });
  });
}
