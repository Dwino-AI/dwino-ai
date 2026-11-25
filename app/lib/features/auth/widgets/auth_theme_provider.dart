import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AuthThemProvider extends StatelessWidget {
  final Widget child;

  const AuthThemProvider({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            side: WidgetStateProperty.all<BorderSide>(BorderSide(width: 1.5, color: theme.colorScheme.primary)),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 16)),
            padding: kIsWeb ? WidgetStateProperty.all<EdgeInsets>(const EdgeInsets.all(19)) : null,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(style: defaultButtonStyle(context)),
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            // overlayColor: WidgetStatePropertyAll(Colors.transparent),
            foregroundColor: WidgetStatePropertyAll(theme.colorScheme.onSurface),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13)),
          ),
        ),
      ),
      child: child,
    );
  }

  ButtonStyle defaultButtonStyle(BuildContext context) {
    final theme = Theme.of(context);
    return ButtonStyle(
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(0))),
      textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
      elevation: WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(theme.colorScheme.surface),
      foregroundColor: WidgetStateProperty.all<Color>(theme.colorScheme.onPrimary),
      backgroundBuilder: (context, states, child) {
        Color bgColor = theme.colorScheme.primary;
        if (states.contains(WidgetState.disabled)) {
          bgColor = theme.disabledColor;
        }

        final isHovered = states.contains(WidgetState.hovered);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: EdgeInsets.only(bottom: 16),
              padding: EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(5),
                boxShadow: isHovered
                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.7), blurRadius: 6, offset: Offset(0, 0))]
                    : null,
              ),
              child: child,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(child: Divider(indent: 20, endIndent: 20)),
                Text(context.tr.common.or, style: theme.textTheme.labelMedium),
                Expanded(child: Divider(indent: 20, endIndent: 20)),
              ],
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}
