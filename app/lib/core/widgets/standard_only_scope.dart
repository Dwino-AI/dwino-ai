import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/state/theme_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Renders [child] in the Standard_Style whatever the app-wide look is (Requirements 3.10, 9.12).
///
/// Used by the screens shown before a look has been chosen: sign-in, email verification, onboarding steps 1 and 2
/// and the Too_Young_Page. The theme is `lightTheme` or `darkTheme` by the stored Brightness_Choice (the platform
/// brightness for System). The Ui_Style and the Local_Copy are not read, so `context.isSpooky` is false below.
///
/// Dialogs, menus, dropdown menus, date pickers, bottom sheets and tooltips copy or read the theme of the context
/// that opens them, and a snackbar is built by the [Scaffold] of the page, so putting the page (with its
/// [Scaffold]) inside this scope is enough for every overlay to resolve the Standard theme.
class StandardOnlyScope extends ConsumerWidget {
  final Widget child;

  const StandardOnlyScope({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = switch (ref.watch(themeChoiceProvider)) {
      ThemePreference.dark => true,
      ThemePreference.light => false,
      ThemePreference.system => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    return Theme(data: dark ? darkTheme : lightTheme, child: child);
  }
}
