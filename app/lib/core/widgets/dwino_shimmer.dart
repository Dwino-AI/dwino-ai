import 'package:dwino_ai/core/utils/context_extensions.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart' show Shimmer;

class DwinoShimmer extends StatelessWidget {
  final Color? backgroundColor;
  final Color? highlightColor;
  final Widget? child;
  final double? width;
  final double? height;
  final double? borderRadius;
  final double? elevation;

  const DwinoShimmer({
    super.key,
    this.backgroundColor,
    this.highlightColor,
    this.child,
    this.width,
    this.height,
    this.borderRadius,
    this.elevation,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: borderRadius != null
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(borderRadius!))
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: elevation,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Shimmer.fromColors(
        baseColor:
            backgroundColor ?? (context.isDarkMode ? const Color.fromARGB(255, 23, 29, 33) : Colors.grey.shade200),
        highlightColor: highlightColor ?? (context.isDarkMode ? Colors.blueGrey.shade900 : Colors.grey.shade300),
        child:
            child ??
            ColoredBox(
              color: Colors.black,
              child: SizedBox(width: width, height: height),
            ),
      ),
    );
  }
}
