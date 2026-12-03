// The "haunting" of the spooky style: a dread level that rises with wrong answers and falls with right ones, and the
// four moods it passes through. Pure Dart, so the maths is tested without a device. The drawing is in
// `haunting_widgets.dart`.

/// Where every round and quiz starts: uneasy, so right answers can lift it and wrong ones can darken it.
const double kHauntingStart = 0.35;

/// How dark the place is.
enum HauntingTier {
  /// Under 0.15. Warm light and drifting fireflies.
  serene,

  /// 0.15 to 0.4. Fog and a flickering candle.
  uneasy,

  /// 0.4 to 0.7. Heavy shadow, cobwebs, eyes in the dark and a heartbeat.
  haunted,

  /// 0.7 and over. Blood-red edges, many eyes, cracks and distant lightning.
  possessed,
}

/// The dread after one answer. A wrong answer closes a quarter of the distance to full dread, so it rises quickly at
/// first and never leaves 0..1. A right answer takes a quarter off.
double hauntingStep(double dread, {required bool good}) {
  final next = good ? dread * 0.75 : dread + (1 - dread) * 0.25;
  return next.clamp(0.0, 1.0);
}

/// The dread before the first answer followed by the dread after each of [answers] (true = right).
List<double> hauntingTrail(Iterable<bool> answers) {
  final trail = <double>[kHauntingStart];
  for (final good in answers) {
    trail.add(hauntingStep(trail.last, good: good));
  }
  return trail;
}

HauntingTier hauntingTier(double dread) {
  if (dread < 0.15) return HauntingTier.serene;
  if (dread < 0.4) return HauntingTier.uneasy;
  if (dread < 0.7) return HauntingTier.haunted;
  return HauntingTier.possessed;
}

/// What the haunting shows at one moment.
class HauntingState {
  /// 0 (calm) to 1 (possessed).
  final double dread;

  /// False before there is anything to react to: nothing is drawn.
  final bool active;

  /// True when the results are on screen: the one-time reveal plays and the effects are stronger.
  final bool finale;

  const HauntingState({required this.dread, this.active = true, this.finale = false});

  /// Nothing drawn.
  static const idle = HauntingState(dread: kHauntingStart, active: false);

  HauntingTier get tier => hauntingTier(dread);

  HauntingState copyWith({double? dread, bool? active, bool? finale}) =>
      HauntingState(dread: dread ?? this.dread, active: active ?? this.active, finale: finale ?? this.finale);

  @override
  bool operator ==(Object other) =>
      other is HauntingState && other.dread == dread && other.active == active && other.finale == finale;

  @override
  int get hashCode => Object.hash(dread, active, finale);
}
