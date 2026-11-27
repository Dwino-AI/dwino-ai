import 'package:dwino_ai/core/design/spooky/spooky_motion.dart' show spookyStill;
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/spider_providers.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

/// The theme button of the navigation panel: a sun or moon in a small bordered box that opens the theme switcher
/// overlay, with the look (Standard, Spooky) and the brightness (dark,
/// light, system; disabled in the spooky look, which is always dark).
class NavigationThemeButton extends ConsumerStatefulWidget {
  const NavigationThemeButton({super.key});

  @override
  ConsumerState<NavigationThemeButton> createState() => _NavigationThemeButtonState();
}

class _NavigationThemeButtonState extends ConsumerState<NavigationThemeButton> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.theme;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final choice = ref.watch(themeChoiceProvider);
    final style = ref.watch(uiStyleChoiceProvider);
    final systemDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final dark = Theme.of(context).brightness == Brightness.dark;

    MenuItemButton lookItem(UiStyle value, String label) => MenuItemButton(
      onPressed: () => ref.read(uiStyleChoiceProvider.notifier).set(value),
      trailingIcon: style == value ? Icon(Symbols.check, size: 20, color: c.brandText) : null,
      child: Text(label, style: text.bodyMedium),
    );

    MenuItemButton item(ThemePreference value, String label, {String? suffix, bool enabled = true}) => MenuItemButton(
      onPressed: enabled ? () => ref.read(themeChoiceProvider.notifier).set(value) : null,
      trailingIcon: choice == value ? Icon(Symbols.check, size: 20, color: c.brandText) : null,
      child: Text.rich(
        TextSpan(
          text: label,
          style: text.bodyMedium,
          children: [
            if (suffix != null)
              TextSpan(
                text: ' $suffix',
                style: text.bodySmall?.copyWith(color: c.textSecondary),
              ),
          ],
        ),
      ),
    );

    final spooky = style == UiStyle.spooky;
    // The brightness cannot be changed in the spooky look: it is always dark. The options stay visible and disabled.
    MenuItemButton brightness(ThemePreference value, String label, {String? suffix}) =>
        item(value, label, suffix: suffix, enabled: !spooky);

    Widget sectionLabel(String label) => Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, DwinoSpacing.sm, DwinoSpacing.lg, DwinoSpacing.xs),
        child: Text(label, style: text.labelMedium),
      ),
    );

    return MenuAnchor(
      childFocusNode: _focus,
      menuChildren: [
        sectionLabel(context.tr.uiStyle.title),
        lookItem(UiStyle.standard, context.tr.uiStyle.standard),
        lookItem(UiStyle.spooky, context.tr.uiStyle.spooky),
        if (spookyStill(context))
          Padding(
            padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, DwinoSpacing.xs, DwinoSpacing.lg, DwinoSpacing.sm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(context.tr.uiStyle.reducedMotionNote, style: text.bodySmall),
            ),
          ),
        const Divider(height: DwinoSpacing.md),
        sectionLabel(t.brightness),
        brightness(ThemePreference.dark, t.dark),
        brightness(ThemePreference.light, t.light),
        brightness(ThemePreference.system, t.system, suffix: systemDark ? t.systemDarkSuffix : t.systemLightSuffix),
        if (spooky)
          Padding(
            padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, DwinoSpacing.xs, DwinoSpacing.lg, DwinoSpacing.sm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(t.alwaysDark, style: text.bodySmall),
            ),
          ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: t.title,
        child: Semantics(
          button: true,
          label: t.title,
          value: switch (choice) {
            ThemePreference.dark => t.dark,
            ThemePreference.light => t.light,
            _ => t.system,
          },
          excludeSemantics: true,
          child: Material(
            color: c.surfaceRaised,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DwinoRadius.sm),
              side: BorderSide(color: c.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: _focus,
              onTap: () => controller.isOpen ? controller.close() : controller.open(),
              child: SizedBox(
                width: double.infinity,
                height: DwinoSpacing.xxl,
                child: Icon(dark ? Symbols.dark_mode : Symbols.wb_sunny, size: 16, color: c.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The theme switcher of the settings screen: the look (Standard or Spooky) and the brightness (Light, Dark or
/// System). The spooky look is always dark, so its brightness options stay visible but disabled.
class ThemeSwitcher extends ConsumerWidget {
  const ThemeSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr;
    final text = Theme.of(context).textTheme;
    final spooky = ref.watch(uiStyleChoiceProvider) == UiStyle.spooky;
    final still = spookyStill(context);
    Widget label(String s) => Semantics(header: true, child: Text(s, style: text.titleSmall));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label(t.uiStyle.title),
        const SizedBox(height: DwinoSpacing.sm),
        const UiStyleSetting(),
        if (still) ...[
          const SizedBox(height: DwinoSpacing.sm),
          Text(t.uiStyle.reducedMotionNote, style: text.bodySmall),
        ],
        if (spooky) ...[
          const SizedBox(height: DwinoSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: ref.watch(spiderPreferenceProvider),
            onChanged: ref.read(spiderPreferenceProvider.notifier).set,
            title: Text(t.uiStyle.spiderTitle),
            subtitle: Text(still ? t.uiStyle.spiderReducedMotion : t.uiStyle.spiderDescription),
          ),
        ],
        const SizedBox(height: DwinoSpacing.lg),
        label(t.theme.brightness),
        const SizedBox(height: DwinoSpacing.sm),
        const ThemeSetting(),
        if (spooky) ...[const SizedBox(height: DwinoSpacing.sm), Text(t.theme.alwaysDark, style: text.bodySmall)],
      ],
    );
  }
}

/// Light, dark or system as a segmented control. Disabled (and still showing the stored choice) while the spooky
/// look is on, because that look is always dark.
class ThemeSetting extends ConsumerWidget {
  const ThemeSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.theme;
    final choice = ref.watch(themeChoiceProvider);
    final spooky = ref.watch(uiStyleChoiceProvider) == UiStyle.spooky;
    return SegmentedChoice<ThemePreference>(
      value: choice,
      enabled: !spooky,
      onChanged: (v) => ref.read(themeChoiceProvider.notifier).set(v),
      options: [
        ChoiceOption(value: ThemePreference.light, label: t.light, icon: Symbols.wb_sunny),
        ChoiceOption(value: ThemePreference.dark, label: t.dark, icon: Symbols.dark_mode),
        ChoiceOption(value: ThemePreference.system, label: t.system, icon: Symbols.contrast),
      ],
    );
  }
}

/// Standard or spooky look as a segmented control.
class UiStyleSetting extends ConsumerWidget {
  const UiStyleSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.uiStyle;
    final choice = ref.watch(uiStyleChoiceProvider);
    return SegmentedChoice<UiStyle>(
      value: choice,
      onChanged: (v) => ref.read(uiStyleChoiceProvider.notifier).set(v),
      options: [
        ChoiceOption(value: UiStyle.standard, label: t.standard, icon: Symbols.palette),
        ChoiceOption(value: UiStyle.spooky, label: t.spooky, icon: Symbols.skull),
      ],
    );
  }
}
