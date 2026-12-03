import 'package:dwino_ai/core/design/spooky/haunting_widgets.dart';
import 'package:dwino_ai/core/design/spooky/spooky_nav.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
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

  /// Drawn glyph of the spooky style, for both the selected and unselected state. Null keeps the standard icons.
  final SpookyGlyphKind? spookyGlyph;
  const AppDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.spookyGlyph,
  });
}

/// A button of the navigation that is not a destination (for example settings). It opens its own screen, so it is
/// never shown as selected. Compact windows show it in the bottom bar after the destinations.
class AppNavAction {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  const AppNavAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });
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

  /// A persistent strip above the page body (for example the processing status bar). It must show nothing when it has
  /// nothing to say, and it handles the top safe area itself.
  final Widget? statusBar;
  final double maxContentWidth;

  /// Draws the spooky backdrop behind the whole page body (not only the centred content) when the style is spooky.
  final bool backdrop;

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
    this.statusBar,
    this.maxContentWidth = DwinoLayout.readingMaxWidth,
    this.backdrop = false,
  });

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

/// The bottom bar of the spooky style sits in a frame with a torn top edge.
Widget _frame(bool spooky, Widget bar) =>
    spooky ? SpookyEdgeFrame(top: true, child: bar) : bar;

class _AppScaffoldState extends State<AppScaffold> {
  /// Null until the user folds or unfolds the panel; then the window size decides.
  bool? _expanded;

  @override
  Widget build(BuildContext context) {
    final size = context.windowSize;
    final c = context.colors;
    final spooky = context.isSpooky;
    final frame = ContentFrame(
      maxWidth: widget.maxContentWidth,
      child: widget.body,
    );
    final bar = widget.statusBar;
    final content = bar == null
        ? frame
        : Column(
            children: [
              bar,
              Expanded(child: frame),
            ],
          );
    // The haunting of the quiz and the game covers the page area only, not the navigation.
    Widget backdrop(Widget body) => HauntingLayer(
      child: spooky && widget.backdrop ? SpookyBackdrop(child: body) : body,
    );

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
        body: backdrop(SafeArea(top: appBar == null, child: content)),
        floatingActionButton: widget.floatingAction,
        // The panel actions (for example Settings) follow the destinations in the bar.
        bottomNavigationBar: _frame(
          spooky,
          NavigationBar(
            selectedIndex: widget.selectedIndex,
            onDestinationSelected: (i) {
              final n = widget.destinations.length;
              i < n
                  ? widget.onDestinationSelected(i)
                  : widget.panelActions[i - n].onPressed();
            },
            destinations: [
              for (final d in widget.destinations)
                if (spooky && d.spookyGlyph != null)
                  // Colour and size come from the IconTheme of the bar; the selected one is lit.
                  NavigationDestination(
                    icon: SpookyNavGlyph(d.spookyGlyph!),
                    selectedIcon: SpookyNavGlyph(d.spookyGlyph!, active: true),
                    label: d.label,
                  )
                else
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              for (final a in widget.panelActions)
                NavigationDestination(icon: Icon(a.icon), label: a.label),
            ],
          ),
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
          Expanded(child: backdrop(SafeArea(left: false, child: content))),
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
    final spooky = context.isSpooky;
    Widget frame(Widget panel) => spooky
        ? SpookyEdgeFrame(child: panel)
        : DecoratedBox(
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              border: Border(right: BorderSide(color: c.hairline)),
            ),
            child: panel,
          );
    final duration = DwinoMotion.resolve(context, DwinoMotion.fast);
    // A zero-length AnimatedSize finishes inside its own layout and throws on the next relayout, so reduced motion
    // skips it and the width changes at once.
    Widget resize(Widget panel) => duration == Duration.zero
        ? panel
        : AnimatedSize(
            duration: duration,
            alignment: AlignmentDirectional.centerStart,
            child: panel,
          );
    return frame(
      resize(
        SizedBox(
          width: expanded
              ? DwinoLayout.navExpandedWidth
              : DwinoLayout.navCollapsedWidth,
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
                                padding: EdgeInsets.symmetric(
                                  horizontal: DwinoSpacing.lg,
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: DwinoLogo(navigateHomeOnWeb: false),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: t.collapse,
                              onPressed: onToggle,
                              icon: const Icon(
                                Symbols.left_panel_close_rounded,
                                size: 20,
                              ),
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
                                  child: DwinoLogo(
                                    symbolOnly: true,
                                    navigateHomeOnWeb: false,
                                    scale: 1,
                                  ),
                                ),
                                SizedBox(width: DwinoSpacing.xs),
                                Icon(Symbols.left_panel_open_rounded, size: 16),
                              ],
                            ),
                          ),
                        ),
                ),
                Expanded(
                  child: _PanelBody(
                    spooky: spooky,
                    itemCount: destinations.length + actions.length,
                    children: [
                      for (var i = 0; i < destinations.length; i++)
                        NavigationItem(
                          label: destinations[i].label,
                          icon: i == selectedIndex
                              ? destinations[i].selectedIcon
                              : destinations[i].icon,
                          spookyGlyph: spooky
                              ? destinations[i].spookyGlyph
                              : null,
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
                  Padding(
                    padding: const EdgeInsets.all(DwinoSpacing.sm),
                    child: footer,
                  ),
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

  /// Spooky style only: a drawn glyph that replaces [icon]. Its colour and size come from the [IconTheme].
  final SpookyGlyphKind? spookyGlyph;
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
    this.spookyGlyph,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foreground = selected ? c.brandText : c.textSecondary;
    final spooky = context.isSpooky;
    final radius = BorderRadius.circular(DwinoRadius.md);
    // Spooky: the current page is a torn slab with a flame and a glowing icon; the others are plain.
    final ShapeBorder? shape = !spooky
        ? null
        : selected
        ? JaggedBorder(
            side: BorderSide(color: c.brand.withValues(alpha: 0.8)),
            chamfer: 8,
            toothDepth: 5,
            toothWidth: 11,
            seed: 4,
          )
        : const BeveledRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          );
    final item = Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.brand.withValues(alpha: 0.16) : Colors.transparent,
        shape: shape,
        borderRadius: shape == null ? radius : null,
        clipBehavior: spooky ? Clip.antiAlias : Clip.none,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          borderRadius: shape == null ? radius : null,
          child: SizedBox(
            height: DwinoLayout.minTarget,
            child: Row(
              mainAxisAlignment: expanded
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (expanded) const SizedBox(width: DwinoSpacing.md + 2),
                if (spooky && spookyGlyph != null)
                  IconTheme(
                    data: IconThemeData(size: 22, color: foreground),
                    child: SpookyNavGlyph(spookyGlyph!, active: selected),
                  )
                else
                  Icon(
                    icon,
                    size: 22,
                    color: foreground,
                    shadows: spooky && selected
                        ? [Shadow(color: c.brand, blurRadius: 12)]
                        : null,
                  ),
                if (expanded) ...[
                  const SizedBox(width: DwinoSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: selected ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                  if (spooky && selected) const SpookyFlame(size: 12),
                  const SizedBox(width: DwinoSpacing.md),
                ] else if (spooky && selected)
                  const Padding(
                    padding: EdgeInsets.only(left: 2),
                    child: SpookyFlame(size: 9),
                  ),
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

/// The scrolling items of the side panel. In the spooky style the free space under the items holds the scenery.
class _PanelBody extends StatelessWidget {
  final bool spooky;
  final int itemCount;
  final List<Widget> children;
  const _PanelBody({
    required this.spooky,
    required this.itemCount,
    required this.children,
  });

  static const _padding = EdgeInsets.all(DwinoSpacing.sm);

  @override
  Widget build(BuildContext context) {
    final list = ListView(padding: _padding, children: children);
    if (!spooky) return list;
    return LayoutBuilder(
      builder: (context, box) {
        // Every item is one target high plus a gap, so the free height under them is known without measuring.
        final used =
            itemCount * (DwinoLayout.minTarget + DwinoSpacing.xs) +
            _padding.vertical;
        final free = box.maxHeight - used;
        return Stack(
          children: [
            if (free >= spookySceneryMinHeight)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: free,
                child: const SpookyPanelScenery(),
              ),
            list,
          ],
        );
      },
    );
  }
}
