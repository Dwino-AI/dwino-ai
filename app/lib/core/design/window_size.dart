import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/material.dart';

/// compact < 600, medium 600 to 839, expanded 840 to 1199, large from 1200 logical pixels.
enum WindowSize {
  compact,
  medium,
  expanded,
  large;

  static WindowSize fromWidth(double width) {
    if (width < DwinoLayout.compactMax) return WindowSize.compact;
    if (width < DwinoLayout.mediumMax) return WindowSize.medium;
    if (width < DwinoLayout.expandedMax) return WindowSize.expanded;
    return WindowSize.large;
  }

  bool get isCompact => this == WindowSize.compact;
  bool get isMediumOrLarger => index >= WindowSize.medium.index;
  bool get isExpandedOrLarger => index >= WindowSize.expanded.index;
}

extension WindowSizeContext on BuildContext {
  WindowSize get windowSize => WindowSize.fromWidth(MediaQuery.sizeOf(this).width);
}

/// Rebuilds with the window size class of the available width (inside panes as well as at screen level).
class WindowSizeBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, WindowSize size) builder;
  const WindowSizeBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) => builder(context, WindowSize.fromWidth(constraints.maxWidth)));
}

/// Centres non-board content and limits its width on large windows.
class ContentFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  const ContentFrame({
    super.key,
    required this.child,
    this.maxWidth = DwinoLayout.readingMaxWidth,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Single pane on compact and medium windows, list and detail side by side from expanded.
/// When [detail] is null the list fills the width (compact flow shows the detail as a pushed route).
class AdaptiveTwoPane extends StatelessWidget {
  final Widget list;
  final Widget? detail;
  final double listWidth;

  const AdaptiveTwoPane({super.key, required this.list, this.detail, this.listWidth = 380});

  @override
  Widget build(BuildContext context) {
    return WindowSizeBuilder(
      builder: (context, size) {
        if (!size.isExpandedOrLarger || detail == null) return list;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: listWidth, child: list),
            VerticalDivider(width: 1, thickness: 1, color: context.colors.hairline),
            Expanded(child: detail!),
          ],
        );
      },
    );
  }
}
