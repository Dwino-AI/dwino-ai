import 'dart:math' as math;

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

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
  WindowSize get windowSize =>
      WindowSize.fromWidth(MediaQuery.sizeOf(this).width);
}

/// Rebuilds with the window size class of the available width (inside panes as well as at screen level).
class WindowSizeBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, WindowSize size) builder;
  const WindowSizeBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        builder(context, WindowSize.fromWidth(constraints.maxWidth)),
  );
}

/// Centres non-board content and limits its width on large windows.
///
/// A mouse wheel or trackpad scroll over the empty margins beside the column is delivered to what sits at the same
/// height in the column, so the page scrolls from anywhere. It does not depend on scroll controllers, so it works
/// for any scrollable and through the nested navigator of the workspace shell.
class ContentFrame extends StatefulWidget {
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
  State<ContentFrame> createState() => _ContentFrameState();
}

class _ContentFrameState extends State<ContentFrame> {
  final _column = GlobalKey();
  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final box = _column.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final local = box.globalToLocal(event.position);
    // Over the column itself the scrollable there gets the event directly.
    if (box.size.contains(local)) return;
    final target = Offset(
      box.size.width / 2,
      local.dy.clamp(0, math.max(0, box.size.height - 1)).toDouble(),
    );
    final toLocal = Matrix4.tryInvert(box.getTransformTo(null));
    if (toLocal == null) return;
    final result = BoxHitTestResult();
    result.addWithRawTransform(
      transform: toLocal,
      position: box.localToGlobal(target),
      hitTest: (result, position) => box.hitTest(result, position: position),
    );
    // The original event, so a scrollable in the column registers it with the pointer signal resolver.
    for (final entry in result.path) {
      entry.target.handleEvent(event.transformed(entry.transform), entry);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerSignal: _onSignal,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        key: _column,
        constraints: BoxConstraints(maxWidth: widget.maxWidth),
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    ),
  );
}

/// Single pane on compact and medium windows, list and detail side by side from expanded.
/// When [detail] is null the list fills the width (compact flow shows the detail as a pushed route).
class AdaptiveTwoPane extends StatelessWidget {
  final Widget list;
  final Widget? detail;
  final double listWidth;

  const AdaptiveTwoPane({
    super.key,
    required this.list,
    this.detail,
    this.listWidth = 380,
  });

  @override
  Widget build(BuildContext context) {
    return WindowSizeBuilder(
      builder: (context, size) {
        if (!size.isExpandedOrLarger || detail == null) return list;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: listWidth, child: list),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: context.colors.hairline,
            ),
            Expanded(child: detail!),
          ],
        );
      },
    );
  }
}
