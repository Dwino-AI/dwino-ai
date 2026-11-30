import 'package:dwino_ai/core/design/page_transitions.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

/// Brand hues of the logo and marketing material. UI colours come from [DwinoColors], which tunes them for contrast.
const dwinoAiRed = Color(0xFFEF6666);
const dwinoAiBlue = Color(0xFF3B82F6);
const dwinoAiGreen = Color(0xFF10B981);
const dwinoAiYellow = Color(0xFFFBBF24);

const _fontFamily = 'GoogleSansFlex';

ThemeData get lightTheme => buildTheme(DwinoColors.light, Brightness.light);
ThemeData get darkTheme => buildTheme(DwinoColors.dark, Brightness.dark);
ThemeData get spookyTheme => buildTheme(DwinoColors.spooky, Brightness.dark, style: UiStyle.spooky);

/// Gothic face of the spooky style: display, headline, title and label roles. Body roles keep the plain face.
const spookyDisplayFont = 'GrenzeGotisch';

TextTheme _textTheme(DwinoColors c, UiStyle style) {
  TextStyle s(double size, FontWeight weight, {double height = 1.4, double letterSpacing = 0, Color? color}) =>
      TextStyle(
        // Not inheriting, like the styles Flutter builds from its typography: when the theme animates between the
        // styles, Flutter interpolates them, and that fails between an inheriting and a non-inheriting style.
        inherit: false,
        textBaseline: TextBaseline.alphabetic,
        decoration: TextDecoration.none,
        leadingDistribution: TextLeadingDistribution.even,
        fontFamily: _fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? c.textPrimary,
      );
  final standard = TextTheme(
    displayLarge: s(44, FontWeight.w600, height: 1.15, letterSpacing: -0.5),
    displayMedium: s(36, FontWeight.w600, height: 1.2, letterSpacing: -0.4),
    // Material 3 default sizes. Every role is set, so the two styles define the same roles and the animated switch
    // between them never meets a role that only one of them sets.
    displaySmall: s(36, FontWeight.w400, height: 44 / 36),
    headlineSmall: s(24, FontWeight.w400, height: 32 / 24),
    headlineLarge: s(30, FontWeight.w600, height: 1.2, letterSpacing: -0.3),
    headlineMedium: s(26, FontWeight.w600, height: 1.25, letterSpacing: -0.2),
    titleLarge: s(20, FontWeight.w600),
    titleMedium: s(17, FontWeight.w600),
    titleSmall: s(15, FontWeight.w600),
    bodyLarge: s(16, FontWeight.w400, height: 1.5),
    bodyMedium: s(15, FontWeight.w400, height: 1.5),
    bodySmall: s(13, FontWeight.w400, color: c.textSecondary),
    labelLarge: s(15, FontWeight.w500, height: 1.2),
    labelMedium: s(13, FontWeight.w500, height: 1.2, color: c.textSecondary),
    labelSmall: s(12, FontWeight.w500, height: 1.2, color: c.textSecondary),
  );
  if (style != UiStyle.spooky) return standard;
  // The gothic face has a small x-height and thin strokes, so its sizes are 2 to 8 logical pixels above the standard
  // scale and its weights one step heavier. It carries display, headline, title and label roles (headings, buttons,
  // navigation, the title line of a list row). The body roles keep the plain face at the standard size, so long text
  // such as tutor replies, summaries and quiz text stays easy to read. A glyph the gothic face lacks falls back to
  // the plain face.
  TextStyle g(double size, int weight, {double height = 1.25, double letterSpacing = 0.3, Color? color}) => TextStyle(
    inherit: false, // see [s] above
    textBaseline: TextBaseline.alphabetic,
    decoration: TextDecoration.none,
    leadingDistribution: TextLeadingDistribution.even,
    fontFamily: spookyDisplayFont,
    fontFamilyFallback: const [_fontFamily],
    fontSize: size,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
    height: height,
    letterSpacing: letterSpacing,
    color: color ?? c.textPrimary,
  );
  return standard.copyWith(
    displayLarge: g(52, 700, height: 1.1),
    displayMedium: g(42, 700),
    headlineLarge: g(36, 700),
    headlineMedium: g(31, 700),
    headlineSmall: g(27, 700),
    titleLarge: g(25, 700),
    titleMedium: g(21, 700),
    titleSmall: g(19, 700),
    labelLarge: g(18, 600, height: 1.2),
    // labelMedium: g(16, 600, height: 1.2, color: c.textSecondary),
    // labelSmall: g(14, 600, height: 1.2, color: c.textSecondary),
  );
}

ColorScheme _scheme(DwinoColors c, Brightness brightness) {
  final base = ColorScheme.fromSeed(seedColor: c.brand, brightness: brightness);
  final onDanger = brightness == Brightness.light ? const Color(0xFFFFFFFF) : const Color(0xFF2A0A0A);
  return base.copyWith(
    primary: c.brand,
    onPrimary: c.onBrand,
    secondary: c.info,
    error: c.dangerText,
    onError: onDanger,
    surface: c.surface,
    onSurface: c.textPrimary,
    onSurfaceVariant: c.textSecondary,
    outline: c.outline,
    outlineVariant: c.hairline,
    surfaceContainerLowest: c.surfaceRaised,
    surfaceContainerLow: c.surfaceRaised,
    surfaceContainer: c.surfaceSunken,
    surfaceContainerHigh: c.surfaceSunken,
    surfaceContainerHighest: c.surfaceSunken,
    shadow: const Color(0xFF000000),
  );
}

/// Builds the app theme from a palette. Every component theme is derived from the palette and the token scales.
ThemeData buildTheme(DwinoColors c, Brightness brightness, {UiStyle style = UiStyle.standard}) {
  final scheme = _scheme(c, brightness);
  final text = _textTheme(c, style);
  final spooky = style == UiStyle.spooky;
  // Spooky buttons have cut corners, like torn paper.
  final OutlinedBorder buttonShape = spooky
      ? const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10)))
      : const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(DwinoRadius.sm)));
  const minSize = Size(DwinoLayout.minTarget, DwinoLayout.minTarget);

  WidgetStateProperty<BorderSide?> focusRing(BorderSide? Function(Set<WidgetState>) rest) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) return BorderSide(color: c.brandText, width: 2);
        return rest(states);
      });

  final filledStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(minSize),
    shape: WidgetStatePropertyAll(buttonShape),
    elevation: const WidgetStatePropertyAll(DwinoElevation.flat),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: DwinoSpacing.xl, vertical: DwinoSpacing.md)),
    textStyle: WidgetStatePropertyAll(text.labelLarge),
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? c.surfaceSunken : c.brand,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.disabled) ? c.textSecondary : c.onBrand,
    ),
    side: focusRing((_) => null),
  );
  final outlinedStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(minSize),
    shape: WidgetStatePropertyAll(buttonShape),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: DwinoSpacing.xl, vertical: DwinoSpacing.md)),
    textStyle: WidgetStatePropertyAll(text.labelLarge),
    foregroundColor: WidgetStatePropertyAll(c.textPrimary),
    side: focusRing((s) => BorderSide(color: s.contains(WidgetState.disabled) ? c.hairline : c.outline)),
  );
  final textStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(minSize),
    shape: WidgetStatePropertyAll(buttonShape),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.sm)),
    textStyle: WidgetStatePropertyAll(text.labelLarge),
    foregroundColor: WidgetStatePropertyAll(c.brandText),
    side: focusRing((_) => null),
  );

  OutlineInputBorder inputBorder(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(DwinoRadius.sm),
    borderSide: BorderSide(color: color, width: width),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: _fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.surface,
    canvasColor: c.surface,
    textTheme: text,
    primaryTextTheme: text,
    dividerColor: c.hairline,
    dividerTheme: DividerThemeData(color: c.hairline, thickness: 1, space: 1),
    focusColor: c.brandText.withValues(alpha: 0.16),
    hoverColor: c.textPrimary.withValues(alpha: 0.05),
    splashFactory: InkSparkle.splashFactory,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: DwinoPageTransitionsBuilder(),
        TargetPlatform.iOS: DwinoPageTransitionsBuilder(),
        TargetPlatform.fuchsia: DwinoPageTransitionsBuilder(),
        TargetPlatform.macOS: DwinoPageTransitionsBuilder(),
        TargetPlatform.linux: DwinoPageTransitionsBuilder(),
        TargetPlatform.windows: DwinoPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.surfaceRaised,
      foregroundColor: c.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(style: filledStyle),
    elevatedButtonTheme: ElevatedButtonThemeData(style: filledStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedStyle),
    textButtonTheme: TextButtonThemeData(style: textStyle),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(minSize),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(DwinoRadius.md))),
        ),
        foregroundColor: WidgetStatePropertyAll(c.textPrimary),
        side: focusRing((_) => null),
      ),
    ),
    cardTheme: CardThemeData(
      color: c.surfaceRaised,
      elevation: DwinoElevation.flat,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      clipBehavior: spooky ? Clip.antiAlias : null,
      shape: spooky
          ? JaggedBorder(side: BorderSide(color: c.hairline), chamfer: 10, toothDepth: 5, toothWidth: 16)
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DwinoRadius.md),
              side: BorderSide(color: c.hairline),
            ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.textSecondary,
      textColor: c.textPrimary,
      // In the spooky style the title line of a row is gothic and its subtitle (for example the last update time) is
      // the plain face.
      titleTextStyle: spooky ? text.titleSmall : null,
      subtitleTextStyle: spooky ? text.bodyMedium?.copyWith(color: c.textSecondary) : null,
      minVerticalPadding: DwinoSpacing.sm,
      shape: spooky
          ? const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)))
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(DwinoRadius.sm)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceRaised,
      contentPadding: const EdgeInsets.symmetric(horizontal: DwinoSpacing.lg, vertical: DwinoSpacing.md),
      border: inputBorder(c.outline),
      enabledBorder: inputBorder(c.outline),
      focusedBorder: inputBorder(c.brandText, 2),
      errorBorder: inputBorder(c.dangerText),
      focusedErrorBorder: inputBorder(c.dangerText, 2),
      labelStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      helperStyle: text.bodySmall,
      errorStyle: text.bodySmall?.copyWith(color: c.dangerText),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: DwinoElevation.floating,
      shape: spooky
          ? JaggedBorder(side: BorderSide(color: c.brand.withValues(alpha: 0.6)), chamfer: 16, toothDepth: 8)
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(DwinoRadius.lg)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: DwinoElevation.floating,
      showDragHandle: true,
      shape: spooky
          ? BeveledRectangleBorder(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              side: BorderSide(color: c.brand.withValues(alpha: 0.6)),
            )
          : const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(DwinoRadius.lg))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.surfaceRaised,
      contentTextStyle: text.bodyMedium,
      elevation: DwinoElevation.floating,
      shape: spooky
          ? JaggedBorder(
              side: BorderSide(color: c.brand.withValues(alpha: 0.6)),
              chamfer: 8,
              toothDepth: 4,
              toothWidth: 14,
            )
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DwinoRadius.md),
              side: BorderSide(color: c.hairline),
            ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      // The spooky bar is filled by its ragged-edged frame, so it is transparent here.
      backgroundColor: spooky ? Colors.transparent : c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: DwinoElevation.flat,
      indicatorColor: c.brand.withValues(alpha: 0.16),
      indicatorShape: spooky
          ? JaggedBorder(side: BorderSide(color: c.brand), chamfer: 8, toothDepth: 4, toothWidth: 10)
          : null,
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.surfaceRaised,
      indicatorColor: c.brand.withValues(alpha: 0.16),
      selectedLabelTextStyle: text.labelMedium?.copyWith(color: c.textPrimary),
      unselectedLabelTextStyle: text.labelMedium,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: c.hairline,
      labelColor: c.textPrimary,
      unselectedLabelColor: c.textSecondary,
      indicatorColor: c.brand,
      labelStyle: text.labelLarge,
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(width: 1.5, color: c.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.brand : null),
      checkColor: WidgetStatePropertyAll(c.onBrand),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.brand,
      linearTrackColor: c.surfaceSunken,
      circularTrackColor: c.surfaceSunken,
    ),
    popupMenuTheme: spooky
        ? PopupMenuThemeData(
            color: c.surfaceRaised,
            surfaceTintColor: Colors.transparent,
            shape: JaggedBorder(side: BorderSide(color: c.brand.withValues(alpha: 0.6)), chamfer: 10, toothDepth: 5),
            textStyle: text.bodyMedium,
          )
        : const PopupMenuThemeData(),
    menuTheme: spooky
        ? MenuThemeData(
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(c.surfaceRaised),
              surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
              shape: WidgetStatePropertyAll(
                JaggedBorder(side: BorderSide(color: c.brand.withValues(alpha: 0.6)), chamfer: 10, toothDepth: 5),
              ),
            ),
          )
        : const MenuThemeData(),
    dropdownMenuTheme: spooky
        ? DropdownMenuThemeData(
            menuStyle: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(c.surfaceRaised),
              surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
              shape: WidgetStatePropertyAll(
                JaggedBorder(side: BorderSide(color: c.brand.withValues(alpha: 0.6)), chamfer: 10, toothDepth: 5),
              ),
            ),
          )
        : const DropdownMenuThemeData(),
    chipTheme: spooky
        ? ChipThemeData(
            shape: BeveledRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(8)),
              side: BorderSide(color: c.outline),
            ),
            backgroundColor: c.surfaceRaised,
            selectedColor: c.brand.withValues(alpha: 0.24),
            labelStyle: text.labelMedium?.copyWith(color: c.textPrimary),
          )
        : const ChipThemeData(),
    switchTheme: spooky
        ? SwitchThemeData(
            thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.onBrand : c.textSecondary,
            ),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.brand : c.surfaceSunken,
            ),
            trackOutlineColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.brand : c.outline,
            ),
          )
        : const SwitchThemeData(),
    segmentedButtonTheme: spooky
        ? SegmentedButtonThemeData(
            style: ButtonStyle(
              shape: WidgetStatePropertyAll(
                BeveledRectangleBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  side: BorderSide(color: c.outline),
                ),
              ),
            ),
          )
        : const SegmentedButtonThemeData(),
    tooltipTheme: TooltipThemeData(
      decoration: spooky
          ? ShapeDecoration(
              color: c.textPrimary,
              shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
            )
          : BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(DwinoRadius.sm)),
      textStyle: text.labelMedium?.copyWith(color: c.surface),
    ),
    extensions: [
      DwinoTokens(
        colors: c,
        style: style,
        // Amounts stay in the plain face in every style: digits are easier to read and compare there.
        numeric: _textTheme(
          c,
          UiStyle.standard,
        ).titleLarge!.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        emphasis: _textTheme(c, UiStyle.standard).titleMedium!,
        emphasisSmall: _textTheme(c, UiStyle.standard).titleSmall!,
      ),
    ],
  );
}
