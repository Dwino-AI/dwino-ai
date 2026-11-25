import 'package:dwino_ai/core/services/telemetry/analytics_events.dart';
import 'package:dwino_ai/core/services/telemetry/error_scrubber.dart';
import 'package:dwino_ai/core/services/telemetry/telemetry_services.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:flutter_test/flutter_test.dart' hide Timeout;

class RecordingAnalytics implements AnalyticsSink {
  final events = <(String, Map<String, Object>)>[];
  final calls = <String>[];
  @override
  Future<void> setCollectionEnabled(bool enabled) async => calls.add('collection:$enabled');
  @override
  Future<void> setConsent({required bool analyticsGranted}) async => calls.add('consent:$analyticsGranted');
  @override
  Future<void> logEvent(String name, Map<String, Object> params) async => events.add((name, params));
  @override
  Future<void> setUserProperty(String name, String? value) async => calls.add('prop:$name=$value');
  @override
  Future<void> resetData() async => calls.add('reset');
}

class RecordingCrash implements CrashSink {
  final errors = <ScrubbedError>[];
  final stacks = <StackTrace?>[];
  final calls = <String>[];
  @override
  Future<void> setCollectionEnabled(bool enabled) async => calls.add('collection:$enabled');
  @override
  Future<void> recordError(ScrubbedError error, StackTrace? stack, {required bool fatal}) async {
    errors.add(error);
    stacks.add(stack);
  }
  @override
  Future<void> log(String line) async => calls.add('log');
  @override
  Future<void> deleteUnsentReports() async => calls.add('deleteUnsent');
}

void main() {
  test('analytics sends nothing until enabled, then only catalogue events', () async {
    final sink = RecordingAnalytics();
    final a = AnalyticsService(sink);
    a.log(const ScreenView('/w/:workspaceId/home'));
    expect(sink.events, isEmpty);
    await a.setEnabled(true);
    a.log(const ScreenView('/w/:workspaceId/home'));
    a.log(const ScreenView('/w/p-ABC/home with spaces')); // not a route pattern code
    await pumpEventQueue();
    expect(sink.events.map((e) => e.$1), ['screen_view']);
    expect(sink.calls, containsAllInOrder(['consent:true', 'collection:true']));
  });

  test('withdrawing analytics stops collection and resets the instance id', () async {
    final sink = RecordingAnalytics();
    final a = AnalyticsService(sink);
    await a.setEnabled(true);
    await a.setEnabled(false);
    expect(sink.calls.sublist(sink.calls.length - 3), ['consent:false', 'collection:false', 'reset']);
    a.log(const CreditLow(WorkspaceKind.personal));
    await pumpEventQueue();
    expect(sink.events, isEmpty);
  });

  test('user properties are limited to the allowed names and code values', () async {
    final sink = RecordingAnalytics();
    final a = AnalyticsService(sink);
    await a.setEnabled(true);
    a.setUserProperty('flavor', 'production');
    a.setUserProperty('email', 'a@b.co');
    a.setUserProperty('locale', 'Ada Lovelace');
    await pumpEventQueue();
    expect(sink.calls.where((c) => c.startsWith('prop:')), ['prop:flavor=production']);
  });

  test('crash reports are scrubbed, sent only while enabled, and unsent ones are dropped on withdrawal', () async {
    final sink = RecordingCrash();
    final c = CrashService(sink: sink);
    c.record(const FormatException('student wrote: my secret'), StackTrace.current);
    await pumpEventQueue();
    expect(sink.errors, isEmpty);
    await c.setEnabled(true);
    final stack = StackTrace.current;
    c.record(const FormatException('student wrote: my secret'), stack, appError: const Timeout());
    c.record(StateError('bad state'), null);
    await pumpEventQueue();
    expect(sink.errors.first.toString(), 'FormatException(timeout)');
    expect(sink.stacks.first, same(stack));
    expect(sink.errors.last.toString(), 'StateError: bad state');
    await c.setEnabled(false);
    expect(sink.calls, contains('deleteUnsent'));
  });

  test('on the web an error becomes a coded app_error event, only with both consents', () async {
    final analytics = RecordingAnalytics();
    final a = AnalyticsService(analytics);
    final c = CrashService(analytics: a); // no Crashlytics sink
    await a.setEnabled(true);
    c.record(Exception('x'), null, appError: const ServerError(), area: 'ai_tutor_llm');
    await pumpEventQueue();
    expect(analytics.events, isEmpty); // crash reports not consented
    await c.setEnabled(true);
    c.record(Exception('x'), null, appError: const ServerError(), area: 'ai_tutor_llm', requestId: 'qabc123');
    await pumpEventQueue();
    expect(analytics.events.single.$1, 'app_error');
    expect(analytics.events.single.$2, {'code': 'server_error', 'area': 'ai_tutor_llm', 'request_id': 'qabc123'});
  });

  test('buckets', () {
    expect(latencyBucket(const Duration(milliseconds: 700)), 'le_1000ms');
    expect(costBucket(2000000), 'le_5');
    expect(countBucket(1000), 'over_100');
  });
}
