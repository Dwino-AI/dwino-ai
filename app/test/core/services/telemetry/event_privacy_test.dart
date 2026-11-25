import 'package:dwino_ai/core/config/app_config.dart';
import 'package:dwino_ai/core/config/collection_policy.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/services/telemetry/telemetry_services.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;
import 'package:kiri_check/kiri_check.dart';

import 'telemetry_services_test.dart' show RecordingAnalytics, RecordingCrash;

/// One instance of every event type, built with the given content-like strings wherever the API takes a string.
List<AnalyticsEvent> _everyEvent(String s) => [
  ScreenView(s),
  const SessionStarted(WorkspaceKind.personal),
  const SessionEnded(WorkspaceKind.teacher, duration: Duration(minutes: 3), turns: 4),
  TutorTurn(outcome: TurnOutcome.reply, latency: const Duration(seconds: 2), videoCount: 3, modelRole: s),
  ModelFallbackEvent(role: s, reason: s),
  CreditPreflight(role: s, maxCostMicro: 5, outcome: CreditOutcome.ok),
  CreditSettle(role: s, chargedMicro: 5, outcome: CreditOutcome.ok, errorCode: s, requestId: s),
  const CreditLow(WorkspaceKind.personal),
  const CreditExhausted(WorkspaceKind.personal),
  DownloadEvent(DownloadPhase.failed, file: s, sizeBytes: 10, errorCode: s),
  CapabilityProbe(feature: s, result: s),
  CapabilityProbe(feature: s, result: s, selfTest: true),
  ConfigInvalid(s),
  CompanionRun(tool: s, producedBy: s, outcome: s),
  const SearchEvent(SearchKind.semantic, 3),
  AppErrorEvent(code: s, area: s, requestId: s),
];

/// Strings that stand for user content: sentences, names, emails, paths with ids, newlines, non-ASCII.
const _content = [
  'Ada Lovelace',
  'ada@example.com',
  'What is 2 + 2?',
  '/w/p-AbC123xyz/sessions/S9',
  'line one\nline two',
  'résumé',
  'C:\\Users\\ada\\notes.pdf',
];

void main() {
  test('the catalogue lists every event the API can build, and nothing in it carries a content field', () {
    final names = {for (final e in _everyEvent('x')) e.name};
    expect(AnalyticsCatalog.params.keys.toSet().containsAll(names), isTrue);
    const forbidden = {
      'text',
      'message',
      'title',
      'name',
      'email',
      'transcript',
      'prompt',
      'content',
      'query',
      'uid',
      'user_id',
      'file_name',
    };
    for (final params in AnalyticsCatalog.params.values) {
      expect(params.intersection(forbidden), isEmpty);
    }
    expect(AnalyticsCatalog.userProperties.intersection(forbidden), isEmpty);
  });

  test('every event with content-like text is rejected before it reaches Analytics', () async {
    final sink = RecordingAnalytics();
    final analytics = AnalyticsService(sink);
    await analytics.setEnabled(true);
    for (final s in _content) {
      for (final e in _everyEvent(s)) {
        if (e.params.values.whereType<String>().contains(s)) analytics.log(e);
      }
    }
    await pumpEventQueue();
    expect(sink.events, isEmpty);
  });

  property('no sent event or parameter value contains arbitrary text it was given', () {
    forAll(string(minLength: 1, maxLength: 40), (raw) async {
      final sink = RecordingAnalytics();
      final analytics = AnalyticsService(sink);
      await analytics.setEnabled(true);
      final s = 'Content $raw'; // capital and space: never a code
      for (final e in _everyEvent(s)) {
        analytics.log(e);
      }
      await pumpEventQueue();
      for (final (_, params) in sink.events) {
        for (final v in params.values) {
          expect(v.toString().contains(s), isFalse);
        }
      }
    });
  });

  property('crash payloads keep type and code, and never the message of a content-carrying error', () {
    forAll(string(minLength: 1, maxLength: 60), (secret) async {
      final sink = RecordingCrash();
      final crash = CrashService(sink: sink);
      await crash.setEnabled(true);
      crash.record(FormatException(secret), StackTrace.current, appError: const ValidationError());
      crash.record(Exception(secret), null);
      await pumpEventQueue();
      expect(sink.errors.map((e) => e.toString()), ['FormatException(validation)', '_Exception']);
      expect(sink.errors.every((e) => e.message == null), isTrue);
    });
  });

  test('crash payloads keep the message of safe sources', () async {
    final sink = RecordingCrash();
    final crash = CrashService(sink: sink);
    await crash.setEnabled(true);
    crash.record(StateError('bad state'), null);
    await pumpEventQueue();
    expect(sink.errors.single.toString(), 'StateError: bad state');
    expect(ErrorScrubber.scrub(ArgumentError('bad arg')).toString(), 'ArgumentError: bad arg');
  });

  test('collection is off for a minor without parental consent, whatever the choices and flavor', () async {
    for (final config in const [AppConfig.dev(), AppConfig.staging(), AppConfig.production()]) {
      for (final a in [null, true, false]) {
        for (final c in [null, true, false]) {
          final policy = CollectionPolicy.resolve(
            config,
            StoredConsent(analytics: a, crashReports: c, blockedForMinor: true),
          );
          final analyticsSink = RecordingAnalytics();
          final crashSink = RecordingCrash();
          final analytics = AnalyticsService(analyticsSink);
          final crash = CrashService(sink: crashSink);
          await analytics.setEnabled(policy.analytics);
          await crash.setEnabled(policy.crashlytics);
          analytics.log(const CreditLow(WorkspaceKind.personal));
          crash.record(StateError('x'), null);
          await pumpEventQueue();
          expect(analyticsSink.events, isEmpty, reason: '$config $a $c');
          expect(crashSink.errors, isEmpty, reason: '$config $a $c');
        }
      }
    }
  });

  test('in production each channel needs its own consent', () async {
    const config = AppConfig.production();
    final policy = CollectionPolicy.resolve(config, const StoredConsent(analytics: true, crashReports: false));
    final crashSink = RecordingCrash();
    final crash = CrashService(sink: crashSink);
    await crash.setEnabled(policy.crashlytics);
    crash.record(StateError('x'), null);
    await pumpEventQueue();
    expect(policy.analytics, isTrue);
    expect(crashSink.errors, isEmpty);
  });
}
