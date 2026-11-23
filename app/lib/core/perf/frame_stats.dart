// Frame-time statistics for the performance budgets (Requirement 40.2). Pure Dart.

/// A frame is janky when it takes longer than one frame at 60 Hz.
const Duration kFrameBudget = Duration(microseconds: 16667);

class FrameStats {
  int frames = 0;
  int slowFrames = 0;
  Duration worst = Duration.zero;

  void add(Duration frame) {
    frames++;
    if (frame > kFrameBudget) slowFrames++;
    if (frame > worst) worst = frame;
  }

  /// Share of frames over the budget, 0 when no frame was seen.
  double get slowShare => frames == 0 ? 0 : slowFrames / frames;

  void reset() {
    frames = 0;
    slowFrames = 0;
    worst = Duration.zero;
  }
}

/// Memory growth over a soak test, as a share of the first sample (Requirement 40.3: at most 10% over 60 minutes).
double memoryGrowth(int firstBytes, int lastBytes) => firstBytes <= 0 ? 0 : (lastBytes - firstBytes) / firstBytes;
