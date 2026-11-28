import 'package:dwino_ai/core/design/spooky/spider_companion.dart';
import 'package:dwino_ai/core/design/spooky/spooky_motion.dart';
import 'package:dwino_ai/core/design/tokens.dart' show UiStyle;
import 'package:dwino_ai/core/routing/app_router.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/state/spider_providers.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final RegExp _tutorSessionPath = RegExp(r'^/w/[^/]+/sessions/[^/]+$');

/// Screens that render in the Standard style whatever the look is, so the spooky spider does not belong there.
const Set<String> _standardOnlyPaths = {AppPaths.signIn, AppPaths.verifyEmail, AppPaths.onboarding};

/// Whether the spider may show on the screen at [path]: not on the Tutor session and not on the Standard-only screens.
bool spiderAllowedOn(String path) => !_tutorSessionPath.hasMatch(path) && !_standardOnlyPaths.contains(path);

/// How many screens that must not show the spider are mounted right now (the Tutor session). Counted by mounted
/// screens and not by the route path, because a screen opened with `push` can leave the router's current path unchanged.
final ValueNotifier<int> _suppressions = ValueNotifier(0);

/// Hides the spider while [child] is mounted. Wrap a screen that must stay free of the spider.
class SpiderFree extends StatefulWidget {
  final Widget child;
  const SpiderFree({super.key, required this.child});

  @override
  State<SpiderFree> createState() => _SpiderFreeState();
}

class _SpiderFreeState extends State<SpiderFree> {
  bool _counted = false;

  @override
  void initState() {
    super.initState();
    // Not during the build: the host listens to this value.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _counted = true;
      _suppressions.value++;
    });
  }

  @override
  void dispose() {
    if (_counted) {
      final value = _suppressions;
      // The host may be rebuilding while the screen goes away.
      SchedulerBinding.instance.addPostFrameCallback((_) => value.value--);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Puts the spider companion above [child] when the look is Spooky, motion is not reduced (or cannot be determined:
/// then it stays hidden), the preference is on and the current screen allows it.
class SpiderHost extends ConsumerStatefulWidget {
  final Widget child;
  const SpiderHost({super.key, required this.child});

  @override
  ConsumerState<SpiderHost> createState() => _SpiderHostState();
}

class _SpiderHostState extends ConsumerState<SpiderHost> {
  GoRouter? _router;
  String _path = '';

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    super.dispose();
  }

  void _onRoute() {
    final path = _router!.routerDelegate.currentConfiguration.uri.path;
    if (path == _path) return;
    void update() {
      if (mounted) setState(() => _path = path);
    }

    // The router can notify while the tree is building (the first route is set during a build).
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => update());
    } else {
      update();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_onRoute);
      _router = router..routerDelegate.addListener(_onRoute);
      _path = router.routerDelegate.currentConfiguration.uri.path;
    }
    final spooky = ref.watch(uiStyleChoiceProvider) == UiStyle.spooky;
    final preferred = ref.watch(spiderPreferenceProvider);
    final still = spookyStill(context);
    return ValueListenableBuilder<int>(
      valueListenable: _suppressions,
      child: widget.child,
      builder: (context, suppressed, child) => SpiderCompanionLayer(
        enabled: spooky && preferred && !still && suppressed == 0 && spiderAllowedOn(_path),
        child: child!,
      ),
    );
  }
}
