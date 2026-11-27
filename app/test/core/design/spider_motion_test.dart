import 'dart:math' as math;

import 'package:dwino_ai/core/design/spooky/spider_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the first step does not jump to the target', () {
    const pointer = Offset(500, 0);
    const pose = SpiderPose(position: Offset.zero);
    final next = spiderStep(pose, pointer, 1 / 60);
    final target = spiderTarget(pointer, pose);
    expect((next.position - pose.position).distance, lessThan(5));
    expect((target - next.position).distance, greaterThan(400));
  });

  test('it stops behind the pointer and never reaches it', () {
    const pointer = Offset(300, 100);
    var pose = const SpiderPose(position: Offset(0, 0));
    for (var i = 0; i < 600; i++) {
      pose = spiderStep(pose, pointer, 1 / 60);
    }
    expect(spiderSettled(pointer, pose), isTrue);
    expect((pose.position - pointer).distance, closeTo(spiderTrailDistance, 1));
  });

  test('the heading turns along the shortest arc across the 180 degree boundary', () {
    final turn = shortestArc(170 * math.pi / 180, -170 * math.pi / 180);
    expect(turn, closeTo(20 * math.pi / 180, 1e-9));
    expect(shortestArc(-170 * math.pi / 180, 170 * math.pi / 180), closeTo(-20 * math.pi / 180, 1e-9));

    // Moving left (towards pi) from a heading just below pi turns up through pi, not the long way round.
    final pose = SpiderPose(
      position: const Offset(0, 0),
      velocity: const Offset(-300, -10),
      heading: 170 * math.pi / 180,
    );
    final next = spiderStep(pose, const Offset(-1000, -10), 1 / 60);
    expect(next.heading.abs(), greaterThan(160 * math.pi / 180));
  });

  test('the heading is held below the speed threshold', () {
    final pose = SpiderPose(
      position: const Offset(0, 0),
      velocity: const Offset(0, spiderHeadingMinSpeed / 4),
      heading: 1,
    );
    // Target right next to the spider, so the speed stays below the threshold.
    final next = spiderStep(pose, const Offset(1, 0), 1 / 60);
    expect(next.speed, lessThan(spiderHeadingMinSpeed));
    expect(next.heading, 1);
  });

  test('the leg phase does not change when no distance is travelled', () {
    const pose = SpiderPose(position: Offset(40, 40), legPhase: 1.5);
    final next = spiderStep(pose, const Offset(40, 40), 1 / 60);
    expect(next.position, pose.position);
    expect(next.legPhase, 1.5);
  });
}
