import 'package:animations/animations.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Route transition shared by the Navigator and go_router pages: shared axis on mobile, fade through on desktop,
/// a plain fade on web (no large-screen motion), and none when reduced motion is on.
Widget dwinoTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (DwinoMotion.reduced(context)) return child;
  if (kIsWeb) return FadeTransition(opacity: CurvedAnimation(parent: animation, curve: DwinoMotion.standard), child: child);
  switch (Theme.of(context).platform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return SharedAxisTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        transitionType: SharedAxisTransitionType.horizontal,
        fillColor: Colors.transparent,
        child: child,
      );
    case TargetPlatform.macOS:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return FadeThroughTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        fillColor: Colors.transparent,
        child: child,
      );
  }
}

class DwinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const DwinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => dwinoTransition(context, animation, secondaryAnimation, child);
}

/// A go_router page that uses [dwinoTransition].
class DwinoPage<T> extends CustomTransitionPage<T> {
  // ignore: prefer_const_constructors_in_immutables
  DwinoPage({required super.child, super.key, super.name, super.arguments, super.restorationId})
    : super(
        transitionsBuilder: dwinoTransition,
        transitionDuration: DwinoMotion.medium,
        reverseTransitionDuration: DwinoMotion.fast,
      );
}
