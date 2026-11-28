import 'dart:math' as math;
import 'dart:ui' show Offset;

// Movement and turning of the Spider_Companion. Pure Dart: no widget tree, no device.

const double _tau = 2 * math.pi;

/// Size of the spider relative to its base drawing (1 = about 20 logical pixels long). Change only this value to
/// resize it: the drawing, the trailing distance and the leg stride scale together, so the motion keeps its feel.
const double spiderSize = 1.6;

/// Below this speed (logical pixels per second) the spider keeps its last heading.
const double spiderHeadingMinSpeed = 12;

/// How far behind the pointer the spider stops, so it never covers the pointer.
const double spiderTrailDistance = 30 * spiderSize;

/// Stiffness of the spring that pulls the spider to its target. The damping is critical, so the spider eases in and
/// out without overshooting.
const double spiderStiffness = 55;

/// The spider never runs faster than this (logical pixels per second).
const double spiderMaxSpeed = 900;

/// The strongest acceleration (logical pixels per second squared), so a far target is approached with a gentle start.
const double spiderMaxAccel = 4000;

/// How quickly the heading closes the gap to the movement direction (per second).
const double spiderTurnRate = 10;

/// Distance travelled for one full leg cycle (logical pixels).
const double spiderStride = 22 * spiderSize;

/// The longest time step the spring integrates in one go; longer frames are split by the caller or clamped.
const double spiderMaxStep = 1 / 30;

/// Under these the spider counts as having arrived: distance to the target and speed.
const double _arriveDistance = 0.5;
const double _arriveSpeed = 4;

/// Where the spider is, how fast it moves, which way it faces and how far its legs have cycled.
class SpiderPose {
  final Offset position;
  final Offset velocity;

  /// Radians, 0 faces right, positive turns clockwise on screen (y grows downwards). Kept in (-pi, pi].
  final double heading;

  /// Radians of leg cycle, grows with the distance travelled.
  final double legPhase;

  const SpiderPose({required this.position, this.velocity = Offset.zero, this.heading = 0, this.legPhase = 0});

  double get speed => velocity.distance;

  /// A resting spider placed [spiderTrailDistance] behind [pointer] (at its lower left), so it does not start on top
  /// of the pointer.
  factory SpiderPose.nextTo(Offset pointer) {
    final away = Offset(-math.cos(math.pi / 4), math.sin(math.pi / 4));
    return SpiderPose(position: pointer + away * spiderTrailDistance, heading: -math.pi / 4);
  }
}

/// [angle] wrapped into (-pi, pi].
double wrapAngle(double angle) {
  var a = angle % _tau;
  if (a > math.pi) a -= _tau;
  if (a <= -math.pi) a += _tau;
  return a;
}

/// The signed turn from [from] to [to] along the shortest arc, in (-pi, pi].
double shortestArc(double from, double to) => wrapAngle(to - from);

/// The point the spider walks to: on the line from [pointer] towards the spider, [spiderTrailDistance] away from the
/// pointer. When the spider is already closer than that, its own position, so it waits instead of backing off.
Offset spiderTarget(Offset pointer, SpiderPose pose) {
  final away = pose.position - pointer;
  final d = away.distance;
  if (d <= spiderTrailDistance) return pose.position;
  return pointer + away / d * spiderTrailDistance;
}

/// Whether the spider has arrived at its target and stands still.
bool spiderSettled(Offset pointer, SpiderPose pose) =>
    pose.speed == 0 && (spiderTarget(pointer, pose) - pose.position).distance < _arriveDistance;

/// One step of [dt] seconds towards the target for [pointer]: a critically damped spring (smooth acceleration and
/// deceleration, no jump), a speed limit, a heading that turns along the shortest arc and is held while the spider is
/// slow, and a leg phase that follows the distance travelled.
SpiderPose spiderStep(SpiderPose pose, Offset pointer, double dt) {
  final h = dt.clamp(0.0, spiderMaxStep);
  if (h == 0) return pose;
  final target = spiderTarget(pointer, pose);
  final damping = 2 * math.sqrt(spiderStiffness);
  var accel = (target - pose.position) * spiderStiffness - pose.velocity * damping;
  if (accel.distance > spiderMaxAccel) accel = accel / accel.distance * spiderMaxAccel;
  var velocity = pose.velocity + accel * h;
  if (velocity.distance > spiderMaxSpeed) velocity = velocity / velocity.distance * spiderMaxSpeed;
  var position = pose.position + velocity * h;

  if ((target - position).distance < _arriveDistance && velocity.distance < _arriveSpeed) {
    // Arrived: stop for good, so the caller can stop its ticker.
    position = target;
    velocity = Offset.zero;
  }

  final travelled = (position - pose.position).distance;
  var heading = pose.heading;
  if (velocity.distance >= spiderHeadingMinSpeed) {
    final want = math.atan2(velocity.dy, velocity.dx);
    heading = wrapAngle(heading + shortestArc(heading, want) * (1 - math.exp(-spiderTurnRate * h)));
  }
  return SpiderPose(
    position: position,
    velocity: velocity,
    heading: heading,
    legPhase: (pose.legPhase + travelled / spiderStride * _tau) % _tau,
  );
}
