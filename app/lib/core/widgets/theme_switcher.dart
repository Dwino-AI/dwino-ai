import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

/// The theme button of the navigation panel: a sun or moon in a small bordered box that opens a menu with dark,
/// light and system.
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
    final systemDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final dark = Theme.of(context).brightness == Brightness.dark;

    MenuItemButton item(ThemePreference value, String label, {String? suffix}) => MenuItemButton(
      onPressed: () => ref.read(themeChoiceProvider.notifier).set(value),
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

    return MenuAnchor(
      childFocusNode: _focus,
      menuChildren: [
        item(ThemePreference.dark, t.dark),
        item(ThemePreference.light, t.light),
        item(ThemePreference.system, t.system, suffix: systemDark ? t.systemDarkSuffix : t.systemLightSuffix),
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

/// Light, dark or system as a segmented control, for the settings screen.
class ThemeSetting extends ConsumerWidget {
  const ThemeSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.theme;
    final choice = ref.watch(themeChoiceProvider);
    return SegmentedChoice<ThemePreference>(
      value: choice,
      onChanged: (v) => ref.read(themeChoiceProvider.notifier).set(v),
      options: [
        ChoiceOption(value: ThemePreference.light, label: t.light, icon: Symbols.wb_sunny),
        ChoiceOption(value: ThemePreference.dark, label: t.dark, icon: Symbols.dark_mode),
        ChoiceOption(value: ThemePreference.system, label: t.system, icon: Symbols.contrast),
      ],
    );
  }
}

/// Standard or spooky look as a segmented control, for the settings screen.
class UiStyleSetting extends ConsumerWidget {
  const UiStyleSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.uiStyle;
    final choice = ref.watch(uiStyleChoiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedChoice<UiStyle>(
          value: choice,
          onChanged: (v) => ref.read(uiStyleChoiceProvider.notifier).set(v),
          options: [
            ChoiceOption(value: UiStyle.standard, label: t.standard, icon: Symbols.palette),
            ChoiceOption(value: UiStyle.spooky, label: t.spooky, icon: Symbols.skull),
          ],
        ),
        if (choice == UiStyle.spooky) ...[
          const SizedBox(height: DwinoSpacing.sm),
          Text(t.spookyThemeNote, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}
