import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

class DwinoLogo extends StatelessWidget {
  final double scale;
  final double spacing;
  final Color? textColor;
  final bool symbolOnly;
  final bool navigateHomeOnWeb;

  const DwinoLogo({
    super.key,
    this.scale = 1.08,
    this.spacing = 4,
    this.textColor,
    this.symbolOnly = false,
    this.navigateHomeOnWeb = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      onTap: kIsWeb && navigateHomeOnWeb ? () => context.go("/") : null,
      child: Row(
        mainAxisSize: .min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: SvgPicture.string("""TODO""", height: 23 * scale),
          ),
          if (!symbolOnly) ...[
            SizedBox(width: spacing),
            Text(
              "wino AI",
              style: theme.textTheme.titleLarge?.copyWith(
                color:
                    textColor ??
                    theme.colorScheme.onSurface.withValues(alpha: 1),
                fontSize: 22 * (scale * 0.98),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
