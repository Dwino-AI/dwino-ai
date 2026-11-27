import 'package:flutter/material.dart';

// The enum lives with the other data enums because the profile stores it.
export 'package:dwino_ai/core/data/models/enums.dart' show UiStyle;
import 'package:dwino_ai/core/data/models/enums.dart' show UiStyle;

/// Semantic colour roles. Widgets read these and never use colour literals.
@immutable
class DwinoColors {
  /// Fill for primary actions and brand emphasis. [onBrand] is readable on it.
  final Color brand;
  final Color onBrand;

  /// Accent fills for icons, borders and badges.
  final Color info;
  final Color warning;
  final Color danger;
  final Color success;

  /// The same hues, tuned to be readable as text on [surface] and [surfaceRaised] (at least 4.5:1).
  final Color brandText;
  final Color infoText;
  final Color warningText;
  final Color dangerText;
  final Color successText;

  /// Surface ladder, from the page background up to raised cards and down to inset areas.
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSunken;

  /// Decorative separator, and the stronger boundary of interactive components (at least 3:1 on [surface]).
  final Color hairline;
  final Color outline;

  final Color textPrimary;
  final Color textSecondary;

  /// Whiteboard paper and default ink.
  final Color boardPaper;
  final Color boardInk;

  const DwinoColors({
    required this.brand,
    required this.onBrand,
    required this.info,
    required this.warning,
    required this.danger,
    required this.success,
    required this.brandText,
    required this.infoText,
    required this.warningText,
    required this.dangerText,
    required this.successText,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.hairline,
    required this.outline,
    required this.textPrimary,
    required this.textSecondary,
    required this.boardPaper,
    required this.boardInk,
  });

  /// Text roles with the surfaces they are drawn on, for contrast checks.
  Map<String, (Color foreground, Color background)> get textPairs => {
    'textPrimary/surface': (textPrimary, surface),
    'textPrimary/surfaceRaised': (textPrimary, surfaceRaised),
    'textPrimary/surfaceSunken': (textPrimary, surfaceSunken),
    'textSecondary/surface': (textSecondary, surface),
    'textSecondary/surfaceRaised': (textSecondary, surfaceRaised),
    'textSecondary/surfaceSunken': (textSecondary, surfaceSunken),
    'onBrand/brand': (onBrand, brand),
    'brandText/surface': (brandText, surface),
    'infoText/surface': (infoText, surface),
    'warningText/surface': (warningText, surface),
    'dangerText/surface': (dangerText, surface),
    'successText/surface': (successText, surface),
    'boardInk/boardPaper': (boardInk, boardPaper),
  };

  static DwinoColors lerp(DwinoColors a, DwinoColors b, double t) {
    Color l(Color x, Color y) => Color.lerp(x, y, t)!;
    return DwinoColors(
      brand: l(a.brand, b.brand),
      onBrand: l(a.onBrand, b.onBrand),
      info: l(a.info, b.info),
      warning: l(a.warning, b.warning),
      danger: l(a.danger, b.danger),
      success: l(a.success, b.success),
      brandText: l(a.brandText, b.brandText),
      infoText: l(a.infoText, b.infoText),
      warningText: l(a.warningText, b.warningText),
      dangerText: l(a.dangerText, b.dangerText),
      successText: l(a.successText, b.successText),
      surface: l(a.surface, b.surface),
      surfaceRaised: l(a.surfaceRaised, b.surfaceRaised),
      surfaceSunken: l(a.surfaceSunken, b.surfaceSunken),
      hairline: l(a.hairline, b.hairline),
      outline: l(a.outline, b.outline),
      textPrimary: l(a.textPrimary, b.textPrimary),
      textSecondary: l(a.textSecondary, b.textSecondary),
      boardPaper: l(a.boardPaper, b.boardPaper),
      boardInk: l(a.boardInk, b.boardInk),
    );
  }

  /// Tuned light palette.
  static const light = DwinoColors(
    brand: Color(0xFF047857),
    onBrand: Color(0xFFFFFFFF),
    info: Color(0xFF2563EB),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFDC2626),
    success: Color(0xFF059669),
    brandText: Color(0xFF047857),
    infoText: Color(0xFF1D4ED8),
    warningText: Color(0xFF92400E),
    dangerText: Color(0xFFB91C1C),
    successText: Color(0xFF047857),
    surface: Color(0xFFFAFAF9),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF1F1EF),
    hairline: Color(0xFFE4E4E0),
    outline: Color(0xFF858580),
    textPrimary: Color(0xFF1A1C1A),
    textSecondary: Color(0xFF575B57),
    boardPaper: Color(0xFFFFFFFF),
    boardInk: Color(0xFF111111),
  );

  /// Spooky palette: ink-violet night, bone text and pumpkin-ember accents. Always dark.
  static const spooky = DwinoColors(
    brand: Color(0xFFFF8A2B),
    onBrand: Color(0xFF1C0B00),
    info: Color(0xFF8FD3FF),
    warning: Color(0xFFFFC857),
    danger: Color(0xFFFF6B7A),
    success: Color(0xFF7CF2A8),
    brandText: Color(0xFFFF9D4D),
    infoText: Color(0xFFA9DEFF),
    warningText: Color(0xFFFFD27A),
    dangerText: Color(0xFFFF9AA5),
    successText: Color(0xFF8DF5B5),
    surface: Color(0xFF0E0A15),
    surfaceRaised: Color(0xFF181122),
    surfaceSunken: Color(0xFF09060F),
    hairline: Color(0xFF33254A),
    outline: Color(0xFF8E7FB0),
    textPrimary: Color(0xFFF1EADB),
    textSecondary: Color(0xFFB9ADCF),
    boardPaper: Color(0xFF140F1C),
    boardInk: Color(0xFFF1EADB),
  );

  /// Tuned dark palette.
  static const dark = DwinoColors(
    brand: Color(0xFF34D399),
    onBrand: Color(0xFF05261B),
    info: Color(0xFF60A5FA),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    success: Color(0xFF34D399),
    brandText: Color(0xFF34D399),
    infoText: Color(0xFF93C5FD),
    warningText: Color(0xFFFBBF24),
    dangerText: Color(0xFFFCA5A5),
    successText: Color(0xFF34D399),
    surface: Color(0xFF131314),
    surfaceRaised: Color(0xFF1C1C1E),
    surfaceSunken: Color(0xFF0E0E0F),
    hairline: Color(0xFF2D2D30),
    outline: Color(0xFF75797A),
    textPrimary: Color(0xFFEDEDED),
    textSecondary: Color(0xFFA3A7A3),
    boardPaper: Color(0xFF1B1B1D),
    boardInk: Color(0xFFF2F2F2),
  );
}

/// 4-point spacing scale.
abstract final class DwinoSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 48;
}

abstract final class DwinoRadius {
  static const double sm = 8;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

/// Tonal elevation levels. Shadows are only for floating layers (sheets, menus, toasts).
abstract final class DwinoElevation {
  static const double flat = 0;
  static const double raised = 1;
  static const double floating = 6;
}

/// Motion durations and curves.
abstract final class DwinoMotion {
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);

  static const Curve standard = Cubic(0.2, 0, 0, 1);
  static const Curve emphasized = Cubic(0.05, 0.7, 0.1, 1);
  static const Curve decelerate = Cubic(0, 0, 0, 1);

  /// Whether the platform or the user asked for reduced motion.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d] unless reduced motion is on, in which case movement is replaced by an immediate update.
  static Duration resolve(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}

/// Window size classes and content widths.
abstract final class DwinoLayout {
  static const double compactMax = 600;
  static const double mediumMax = 840;
  static const double expandedMax = 1200;

  static const double readingMaxWidth = 1040;
  static const double dashboardMaxWidth = 1280;

  /// Width of the side navigation panel, expanded and folded.
  static const double navExpandedWidth = 245;
  static const double navCollapsedWidth = 72;

  /// Minimum touch target on every platform.
  static const double minTarget = 48;
}

/// Sizes of the controls that float over the whiteboard: small, so the board keeps the space.
abstract final class DwinoBoardChrome {
  static const double barRadius = 16;
  static const double clusterRadius = 12;
  static const double elevation = 2;
  static const double opacity = 0.94;
  static const double barPadding = 4;
  static const double gap = 2;
  static const double groupGap = 6;

  /// Distance of the bars from the board edges, and from the top (under the status pill) on wide layouts.
  static const double edgeInset = 10;
  static const double topInset = 64;
  static const double compactInset = 8;

  static const double buttonSize = 40;
  static const double icon = 20;
  static const double iconSmall = 17;
  static const double iconPen = 19;
  static const double iconClear = 22;
  static const double iconFullscreen = 18;

  static const double swatch = 24;
  static const double swatchIcon = 13;
  static const double swatchBorder = 2;
  static const double paletteSwatch = 38;
  static const double paletteWidth = 264;

  static const double sliderThumbRadius = 8;
  static const double sliderLength = 56;
  static const double sliderLengthHorizontal = 104;
  static const double sliderThickness = 28;
  static const double sizeLabel = 10;
}

/// Everything a widget needs from the design system, as a [ThemeExtension] on the app theme.
@immutable
class DwinoTokens extends ThemeExtension<DwinoTokens> {
  final DwinoColors colors;
  final UiStyle style;

  /// Tabular figures for credit amounts, so digits do not jump as values change.
  final TextStyle numeric;

  /// Emphasised lines of long text, such as a quiz question or a claim. The same look as `titleMedium` and `titleSmall`
  /// in the standard style, and always the plain face in the spooky style, where those roles are gothic.
  final TextStyle emphasis;
  final TextStyle emphasisSmall;

  const DwinoTokens({
    required this.colors,
    required this.numeric,
    required this.emphasis,
    required this.emphasisSmall,
    this.style = UiStyle.standard,
  });

  @override
  DwinoTokens copyWith({
    DwinoColors? colors,
    TextStyle? numeric,
    TextStyle? emphasis,
    TextStyle? emphasisSmall,
    UiStyle? style,
  }) => DwinoTokens(
    colors: colors ?? this.colors,
    numeric: numeric ?? this.numeric,
    emphasis: emphasis ?? this.emphasis,
    emphasisSmall: emphasisSmall ?? this.emphasisSmall,
    style: style ?? this.style,
  );

  @override
  DwinoTokens lerp(ThemeExtension<DwinoTokens>? other, double t) {
    if (other is! DwinoTokens) return this;
    return DwinoTokens(
      colors: DwinoColors.lerp(colors, other.colors, t),
      numeric: TextStyle.lerp(numeric, other.numeric, t)!,
      emphasis: TextStyle.lerp(emphasis, other.emphasis, t)!,
      emphasisSmall: TextStyle.lerp(emphasisSmall, other.emphasisSmall, t)!,
      style: t < 0.5 ? style : other.style,
    );
  }
}

extension DwinoTokensContext on BuildContext {
  DwinoTokens get tokens => Theme.of(this).extension<DwinoTokens>()!;
  DwinoColors get colors => tokens.colors;
  bool get isSpooky => tokens.style == UiStyle.spooky;
}
