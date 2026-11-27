import 'dart:math' as math;

import 'package:flutter/widgets.dart';

const double _tau = 2 * math.pi;

/// Brightness of a flickering decoration (0 to 1 of its full glow) when motion is reduced: steady, and well above the
/// 70 percent floor of the static pose.
const double spookyStillGlow = 0.85;

/// Whether looping animation must stand still: the platform asked for reduced motion, or the setting cannot be
/// determined (no [MediaQuery] above [context]). Depends on the setting, so a widget that reads it in
/// `didChangeDependencies` reacts when the user turns it on or off, without a restart.
bool spookyStill(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? true;

/// Starts or stops [controller] to follow [still]: stopped at [restAt] while still, looping otherwise. Safe to call on
/// every dependency change. A controller of a hidden screen is silenced by its `TickerMode`, not here.
void spookySyncLoop(AnimationController controller, bool still, {bool reverse = false, double restAt = 0.3}) {
  if (still) {
    controller.stop();
    controller.value = restAt;
  } else if (!controller.isAnimating) {
    controller.repeat(reverse: reverse);
  }
}

/// Candle-like brightness in 0.35 to 1 at loop position [v] (0 to 1) of a loop that lasts [loopSeconds].
///
/// Three slow sines (about 0.6, 1.1 and 2.3 cycles per second, rounded to whole cycles per loop so the loop closes
/// without a jump) and an occasional smooth dip. Brightness never changes by more than 10 percent of full between two
/// frames at 60 frames per second, and never drops under 35 percent.
double spookyFlicker(double v, {required double loopSeconds}) {
  int cycles(double hz) => math.max(1, (hz * loopSeconds).round());
  final f =
      math.sin(_tau * v * cycles(0.6)) * 0.5 +
      math.sin(_tau * v * cycles(1.1) + 1) * 0.3 +
      math.sin(_tau * v * cycles(2.3) + 2) * 0.2;
  // A dip where a slow sine passes 0.7 to 1, eased in and out so there is no step.
  final x = ((math.sin(_tau * v * cycles(0.25)) - 0.7) / 0.3).clamp(0.0, 1.0);
  final dip = 0.35 * x * x * (3 - 2 * x);
  return (0.72 + 0.28 * f - dip).clamp(0.35, 1.0);
}
