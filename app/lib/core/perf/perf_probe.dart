// A measuring aid for the performance budgets (Requirement 40.12): with `--dart-define=PERF_PROBE=true` the app logs
// the share of slow frames and the resident memory every minute, as numbers only. Off in every normal build. The
// procedure and the results table are in `docs/performance.md`.
import 'dart:async';

import 'package:dwino_ai/core/perf/frame_stats.dart';
import 'package:dwino_ai/core/perf/process_memory.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:flutter/scheduler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/perf/perf_probe.g.dart';

const bool kPerfProbe = bool.fromEnvironment('PERF_PROBE');

@Riverpod(keepAlive: true)
void perfProbe(Ref ref) {
  if (!kPerfProbe) return;
  final stats = FrameStats();
  final started = DateTime.now();
  void onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      stats.add(t.totalSpan);
    }
  }

  SchedulerBinding.instance.addTimingsCallback(onTimings);
  final timer = Timer.periodic(const Duration(minutes: 1), (_) {
    AppLog.info(
      LogCode.perfSample,
      fields: {
        'minutes': DateTime.now().difference(started).inMinutes,
        'frames': stats.frames,
        'slowPermille': (stats.slowShare * 1000).round(),
        'worstMs': stats.worst.inMilliseconds,
        'rssMb': ((residentSetBytes() ?? 0) / (1024 * 1024)).round(),
      },
    );
    stats.reset();
  });
  ref.onDispose(() {
    timer.cancel();
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
  });
}
