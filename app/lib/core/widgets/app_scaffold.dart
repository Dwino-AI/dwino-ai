import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:flutter/material.dart';

class AppDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const AppDestination({required this.icon, required this.selectedIcon, required this.label});
}

/// Adaptive navigation shell: bottom bar (compact), rail (medium), extended sidebar (expanded and large).
/// Content is centred with a maximum width.
class AppScaffold extends StatelessWidget {
  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? header;
  final List<Widget> actions;
  final Widget? floatingAction;
  final double maxContentWidth;

  const AppScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.header,
    this.actions = const [],
    this.floatingAction,
    this.maxContentWidth = DwinoLayout.readingMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final size = context.windowSize;
    final c = context.colors;
    final content = ContentFrame(maxWidth: maxContentWidth, child: body);

    final appBar = (header != null || actions.isNotEmpty)
        ? AppBar(
            automaticallyImplyLeading: false,
            titleSpacing: DwinoSpacing.lg,
            title: header,
            actions: [...actions, const SizedBox(width: DwinoSpacing.sm)],
            shape: Border(bottom: BorderSide(color: c.hairline)),
          )
        : null;

    if (size.isCompact) {
      return Scaffold(
        appBar: appBar,
        body: SafeArea(top: appBar == null, child: content),
        floatingActionButton: floatingAction,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          destinations: [
            for (final d in destinations)
              NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
          ],
        ),
      );
    }

    final extended = size.isExpandedOrLarger;
    return Scaffold(
      appBar: appBar,
      floatingActionButton: floatingAction,
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              minExtendedWidth: 220,
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                    padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.xs),
                  ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: c.hairline),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }
}
