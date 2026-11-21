import 'package:flutter/material.dart';

class LoadableWidget extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final Widget Function(BuildContext context)? loadingBuilder;
  final Color? barrierColor;

  const LoadableWidget({
    super.key,
    required this.isLoading,
    required this.child,
    this.loadingBuilder,
    this.barrierColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        child,
        if (isLoading)
          Positioned.fill(
            child: ColoredBox(
              color: barrierColor ?? theme.colorScheme.surface.withValues(alpha: 0.5),
              child: loadingBuilder?.call(context) ?? Center(child: CircularProgressIndicator.adaptive()),
            ),
          ),
      ],
    );
  }
}
