import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/widgets/dwino_ai_logo.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

class AppDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const AppDestination({required this.icon, required this.selectedIcon, required this.label});
}

/// A button of the navigation that is not a destination (for example settings). It opens its own screen, so it is
/// never shown as selected. Compact windows show it in the bottom bar after the destinations.
class AppNavAction {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  const AppNavAction({required this.icon, required this.label, required this.onPressed});
}

/// Adaptive navigation shell: a bottom bar on compact windows, a collapsible side panel from medium windows up.
/// The panel is expanded by default from the expanded window size class and the user can fold it at any size.
/// Content is centred with a maximum width.
class AppScaffold extends StatefulWidget {
  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;

  /// Title area and actions of the top bar. Only compact windows show the top bar.
  final Widget? header;
  final List<Widget> actions;

  /// Shown at the bottom of the side panel, under a divider. It receives whether the panel is expanded.
  final Widget Function(bool expanded)? panelFooter;

  /// Listed right after the destinations of the side panel.
  final List<AppNavAction> panelActions;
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
    this.panelFooter,
    this.panelActions = const [],
    this.floatingAction,
    this.maxContentWidth = DwinoLayout.readingMaxWidth,
  });

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  /// Null until the user folds or unfolds the panel; then the window size decides.
  bool? _expanded;

  @override
  Widget build(BuildContext context) {
    final size = context.windowSize;
    final c = context.colors;
    final content = ContentFrame(maxWidth: widget.maxContentWidth, child: widget.body);

    if (size.isCompact) {
      final appBar = (widget.header != null || widget.actions.isNotEmpty)
          ? AppBar(
              automaticallyImplyLeading: false,
              titleSpacing: DwinoSpacing.lg,
              title: widget.header,
              actions: [
                ...widget.actions,
                const SizedBox(width: DwinoSpacing.sm),
              ],
              shape: Border(bottom: BorderSide(color: c.hairline)),
            )
          : null;
      return Scaffold(
        appBar: appBar,
        body: SafeArea(top: appBar == null, child: content),
        floatingActionButton: widget.floatingAction,
        // The panel actions (for example Settings) follow the destinations in the bar.
        bottomNavigationBar: NavigationBar(
          selectedIndex: widget.selectedIndex,
          onDestinationSelected: (i) {
            final n = widget.destinations.length;
            i < n ? widget.onDestinationSelected(i) : widget.panelActions[i - n].onPressed();
          },
          destinations: [
            for (final d in widget.destinations)
              NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
            for (final a in widget.panelActions) NavigationDestination(icon: Icon(a.icon), label: a.label),
          ],
        ),
      );
    }

    final expanded = _expanded ?? size.isExpandedOrLarger;
    return Scaffold(
      floatingActionButton: widget.floatingAction,
      body: Row(
        children: [
          NavigationPanel(
            key: const ValueKey('navigation-panel'),
            expanded: expanded,
            destinations: widget.destinations,
            selectedIndex: widget.selectedIndex,
            onDestinationSelected: widget.onDestinationSelected,
            footer: widget.panelFooter?.call(expanded),
            actions: widget.panelActions,
            onToggle: () => setState(() => _expanded = !expanded),
          ),
          Expanded(child: SafeArea(left: false, child: content)),
        ],
      ),
    );
  }
}

/// The side panel: logo and fold button, the destinations and the extra actions, and an optional footer.
class NavigationPanel extends StatelessWidget {
  final bool expanded;
  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget? footer;
  final List<AppNavAction> actions;
  final VoidCallback onToggle;

  const NavigationPanel({
    super.key,
    required this.expanded,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onToggle,
    this.footer,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tr.nav;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        border: Border(right: BorderSide(color: c.hairline)),
      ),
      child: AnimatedSize(
        duration: DwinoMotion.resolve(context, DwinoMotion.fast),
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: expanded ? DwinoLayout.navExpandedWidth : DwinoLayout.navCollapsedWidth,
          child: SafeArea(
            right: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: DwinoLayout.minTarget + DwinoSpacing.sm,
                  child: expanded
                      ? Row(
                          children: [
                            const Expanded(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: DwinoSpacing.lg),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: DwinoLogo(navigateHomeOnWeb: false),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: t.collapse,
                              onPressed: onToggle,
                              icon: const Icon(Symbols.left_panel_close_rounded, size: 20),
                            ),
                          ],
                        )
                      : Center(
                          child: IconButton(
                            tooltip: t.expand,
                            onPressed: onToggle,
                            padding: EdgeInsets.zero,
                            icon: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ExcludeSemantics(
                                  child: DwinoLogo(symbolOnly: true, navigateHomeOnWeb: false, scale: 1),
                                ),
                                SizedBox(width: DwinoSpacing.xs),
                                Icon(Symbols.left_panel_open_rounded, size: 16),
                              ],
                            ),
                          ),
                        ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(DwinoSpacing.sm),
                    children: [
                      for (var i = 0; i < destinations.length; i++)
                        NavigationItem(
                          label: destinations[i].label,
                          icon: i == selectedIndex ? destinations[i].selectedIcon : destinations[i].icon,
                          expanded: expanded,
                          selected: i == selectedIndex,
                          onTap: () => onDestinationSelected(i),
                        ),
                      for (final a in actions)
                        NavigationItem(
                          label: a.label,
                          icon: a.icon,
                          expanded: expanded,
                          selected: false,
                          onTap: a.onPressed,
                        ),
                    ],
                  ),
                ),
                if (footer != null) ...[
                  Divider(height: 1, thickness: 1, color: c.hairline),
                  Padding(padding: const EdgeInsets.all(DwinoSpacing.sm), child: footer),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of the side panel: icon only when folded (the label is its tooltip), icon and label when expanded.
class NavigationItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool expanded;
  final bool selected;
  final VoidCallback onTap;

  const NavigationItem({
    super.key,
    required this.label,
    required this.icon,
    required this.expanded,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foreground = selected ? c.brandText : c.textSecondary;
    final radius = BorderRadius.circular(DwinoRadius.md);
    final item = Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.brand.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: DwinoLayout.minTarget,
            child: Row(
              mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                if (expanded) const SizedBox(width: DwinoSpacing.md + 2),
                Icon(icon, size: 22, color: foreground),
                if (expanded) ...[
                  const SizedBox(width: DwinoSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: foreground, fontWeight: selected ? FontWeight.w600 : null),
                    ),
                  ),
                  const SizedBox(width: DwinoSpacing.md),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: DwinoSpacing.xs),
      child: expanded ? item : Tooltip(message: label, child: item),
    );
  }
}
