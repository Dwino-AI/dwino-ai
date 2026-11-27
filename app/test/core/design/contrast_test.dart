import 'dart:math';

import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05);
}

void main() {
  for (final entry in {'light': DwinoColors.light, 'dark': DwinoColors.dark, 'spooky': DwinoColors.spooky}.entries) {
    group('${entry.key} palette', () {
      final colors = entry.value;

      for (final pair in colors.textPairs.entries) {
        test('text role ${pair.key} has at least 4.5:1 contrast', () {
          final (fg, bg) = pair.value;
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
        });
      }

      test('interactive boundaries (outline) have at least 3:1 contrast on every surface', () {
        for (final surface in [colors.surface, colors.surfaceRaised, colors.surfaceSunken]) {
          expect(contrast(colors.outline, surface), greaterThanOrEqualTo(3.0));
        }
      });

      test('status accent fills are visible against the surface (2:1) for icons', () {
        for (final accent in [colors.info, colors.danger, colors.success, colors.warning, colors.brand]) {
          expect(contrast(accent, colors.surface), greaterThanOrEqualTo(2.0));
        }
      });
    });
  }

  test('theme text styles use readable colours on the scaffold background', () {
    for (final theme in [lightTheme, darkTheme]) {
      final bg = theme.scaffoldBackgroundColor;
      for (final style in [
        theme.textTheme.displayLarge,
        theme.textTheme.titleLarge,
        theme.textTheme.bodyLarge,
        theme.textTheme.bodyMedium,
        theme.textTheme.bodySmall,
        theme.textTheme.labelMedium,
        theme.textTheme.labelSmall,
      ]) {
        expect(contrast(style!.color!, bg), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('colour scheme pairs used by Material components are readable', () {
    for (final theme in [lightTheme, darkTheme]) {
      final s = theme.colorScheme;
      expect(contrast(s.onPrimary, s.primary), greaterThanOrEqualTo(4.5));
      expect(contrast(s.onError, s.error), greaterThanOrEqualTo(4.5));
      expect(contrast(s.onSurface, s.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(s.onSurfaceVariant, s.surface), greaterThanOrEqualTo(4.5));
    }
  });

  test('tokens are attached to both themes', () {
    expect(lightTheme.extension<DwinoTokens>()!.colors.surface, DwinoColors.light.surface);
    expect(darkTheme.extension<DwinoTokens>()!.colors.surface, DwinoColors.dark.surface);
  });
}
