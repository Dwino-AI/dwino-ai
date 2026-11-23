import 'package:dwino_ai/core/perf/frame_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('counts frames over one 60 Hz frame and keeps the worst', () {
    final s = FrameStats();
    for (final ms in [8, 12, 16, 17, 40]) {
      s.add(Duration(milliseconds: ms));
    }
    expect(s.frames, 5);
    expect(s.slowFrames, 2);
    expect(s.slowShare, closeTo(0.4, 1e-9));
    expect(s.worst, const Duration(milliseconds: 40));
    s.reset();
    expect((s.frames, s.slowShare, s.worst), (0, 0.0, Duration.zero));
  });

  test('memory growth is relative to the first sample and safe for zero', () {
    expect(memoryGrowth(300, 330), closeTo(0.1, 1e-9));
    expect(memoryGrowth(300, 290), lessThan(0));
    expect(memoryGrowth(0, 100), 0);
  });
}
