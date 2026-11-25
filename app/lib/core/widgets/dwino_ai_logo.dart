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
            child: SvgPicture.string(
              """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 950 1000"><defs><linearGradient id="a" gradientUnits="userSpaceOnUse" x1="250" y1="81" x2="360" y2="740"><stop offset="0%" stop-color="#dc4a00"/><stop offset="45%" stop-color="#f18500"/><stop offset="80%" stop-color="#f8a900"/><stop offset="100%" stop-color="#fbc100"/></linearGradient><linearGradient id="b" gradientUnits="userSpaceOnUse" x1="140" y1="800" x2="720" y2="480"><stop offset="0%" stop-color="#7bc400"/><stop offset="40%" stop-color="#5cb900"/><stop offset="72%" stop-color="#2da800"/><stop offset="100%" stop-color="#099400"/></linearGradient><linearGradient id="c" gradientUnits="userSpaceOnUse" x1="340" y1="150" x2="710" y2="850"><stop offset="0%" stop-color="#f3b600"/><stop offset="38%" stop-color="#d8d200"/><stop offset="68%" stop-color="#a9d300"/><stop offset="100%" stop-color="#76c700"/></linearGradient></defs><path fill="url(#a)" d="M127 156c0-41.4 33.6-75 75-75h262c-82 0-149 80-149 179h-8c0 150 88 240 231 240-143 0-231 90-231 240h8c-101 0-188-67-188-154Z" transform="translate(-97.75 -74.75)scale(1.15)"/><path fill="url(#b)" d="M127 578c0 89 81 162 180 162h153c136 0 243-106 243-240 0-61.64-22.64-117.36-60.34-159.55C708 412 740 465 740 525c0 130-92 361-205 389-23 3-47 4-70 4H202c-41.4 0-75-33.6-75-75Z" transform="translate(-97.75 -74.75)scale(1.15)"/><path fill="url(#c)" d="M456 81h9c246 0 410 168 410 419 0 228.41-135.81 387.26-345.7 414.1C625 888 730 640 730 525c0-65-25.9-115.7-87.34-184.55C598.42 290.91 533.44 260 460 260H307c0-99 67-179 149-179" transform="translate(-97.75 -74.75)scale(1.15)"/></svg>""",
              height: 23 * scale,
            ),
          ),
          if (!symbolOnly) ...[
            SizedBox(width: spacing),
            Text(
              "wino AI",
              style: theme.textTheme.titleLarge?.copyWith(
                color: textColor ?? theme.colorScheme.onSurface.withValues(alpha: 1),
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
