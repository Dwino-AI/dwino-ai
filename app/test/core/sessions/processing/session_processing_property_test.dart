// Feature: dwino-ai-platform, Property 69: Session processing job lifecycle
import 'package:dwino_ai/core/ai/inference_router.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiri_check/kiri_check.dart';

import 'processing_harness.dart';

void main() {
  property('at most one job runs, a session has one job, cancelled jobs store nothing, and every job ends', () {
    forAll(list(combine2(integer(min: 0, max: 7), integer(min: 0, max: 3)), maxLength: 40), (ops) async {
      final h = ProcessingHarness();
      for (var i = 0; i < 4; i++) {
        h.addSession('s$i');
      }
      // Whether each answered call had been cancelled when its answer arrived, by session.
      final answeredCancelled = <String, bool>{};
      for (final (op, n) in ops) {
        final id = 's$n';
        switch (op) {
          case 0:
            h.request(id);
          case 1:
            h.request(id, manual: true);
          case 2:
            h.service.cancel(id);
          case 3:
            h.service.cancelAll();
          case 4 || 5:
            final open = h.calls.where((c) => !answeredCancelled.containsKey('${h.calls.indexOf(c)}')).toList();
            if (open.isNotEmpty) {
              final call = open.first;
              answeredCancelled['${h.calls.indexOf(call)}'] = call.token.isCancelled;
              if (op == 4) {
                call.answer();
              } else {
                call.fail(const InferenceFailed(NetworkUnavailable()));
              }
            }
          case 6:
            h.sessions.remove(id);
          case 7:
            break;
        }
        await h.settle();

        final snapshot = h.now;
        final ids = snapshot.jobs.map((j) => j.sessionId).toList();
        expect(ids.toSet().length, ids.length, reason: 'a session has at most one job');
        expect(h.maxInFlight, lessThanOrEqualTo(1), reason: 'one model call at a time');
        if (snapshot.failure != null) expect(snapshot.hasJob(snapshot.failure!.job.sessionId), isFalse);
      }
      // Answer everything that is left: every job ends and nothing stays `processing`.
      for (var guard = 0; guard < 20; guard++) {
        final open = h.calls.where((c) => !answeredCancelled.containsKey('${h.calls.indexOf(c)}')).toList();
        if (open.isEmpty) break;
        answeredCancelled['${h.calls.indexOf(open.first)}'] = open.first.token.isCancelled;
        open.first.answer();
        await h.settle();
      }
      expect(h.now.jobs, isEmpty);

      // A summary is stored only for a call that was not cancelled, and at most once per call.
      final calls = h.calls;
      final storedFor = h.stored.map((s) => s.$1.id).toList();
      final liveCalls = <String>[
        for (var i = 0; i < calls.length; i++)
          if (answeredCancelled['$i'] == false) calls[i].job.sessionId!,
      ];
      expect(storedFor.length, lessThanOrEqualTo(liveCalls.length));
      for (final id in storedFor.toSet()) {
        expect(liveCalls.contains(id), isTrue, reason: 'a cancelled job stored a summary for $id');
      }
    }, maxExamples: 60);
  });
}
