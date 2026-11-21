// The Analytics_Event catalogue (Requirement 36.2 to 36.4, design "Event taxonomy"). Pure Dart.
//
// Events are typed: every parameter is an enum, a bucket, a small count or a code that matches [kCodePattern].
// There is no constructor that takes free text, so user content cannot reach Analytics by construction, and
// [AnalyticsCatalog.validate] rejects anything outside the catalogue as a second line of defence.

/// Identifiers, codes and route patterns: lowercase ASCII, digits and `_ - . : /`, at most 100 characters.
final RegExp kCodePattern = RegExp(r'^[a-z0-9_.:/\-]{1,100}$');

/// A route pattern: lowercase literal segments and `:camelCase` parameters, for example `/w/:workspaceId/home`.
/// A concrete path with mixed-case ids does not match.
final RegExp kRoutePattern = RegExp(r'^/$|^(/([a-z0-9_\-]+|:[a-z][A-Za-z]*))+$');

/// A Request_Id (Requirement 36.10): random, never derived from user data.
final RegExp kRequestIdPattern = RegExp(r'^[A-Za-z0-9_\-]{1,64}$');

/// Upper bounds of the numeric buckets; values beyond the last one fall into `over_<last>`.
String bucket(num value, List<num> bounds, {String unit = ''}) {
  for (final b in bounds) {
    if (value <= b) return 'le_$b$unit';
  }
  return 'over_${bounds.last}$unit';
}

String durationBucket(Duration d) => bucket(d.inSeconds, const [10, 60, 300, 900, 1800, 3600], unit: 's');
String latencyBucket(Duration d) => bucket(d.inMilliseconds, const [500, 1000, 2000, 4000, 8000, 16000], unit: 'ms');
String countBucket(int n) => bucket(n, const [0, 1, 5, 10, 25, 50, 100]);

/// Micro-credits in credit buckets.
String costBucket(int micro) => bucket(micro / 1000000, const [0.01, 0.05, 0.1, 0.5, 1, 5]);
String sizeBucket(int bytes) => bucket(bytes / (1024 * 1024), const [1, 10, 50, 100, 500, 1000], unit: 'mb');

/// One event. [params] holds only strings that match the catalogue and integers.
sealed class AnalyticsEvent {
  const AnalyticsEvent();
  String get name;
  Map<String, Object> get params;
}

String _code(Object v) => v is Enum ? _snake(v.name) : v.toString();
String _snake(String s) => s.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

final class ScreenView extends AnalyticsEvent {
  /// The route pattern, for example `/w/:workspaceId/home`, never a path with ids.
  final String screen;
  const ScreenView(this.screen);
  @override
  String get name => 'screen_view';
  @override
  Map<String, Object> get params => {'screen': screen};
}

enum WorkspaceKind { personal, teacher }

final class SessionStarted extends AnalyticsEvent {
  final WorkspaceKind workspace;
  const SessionStarted(this.workspace);
  @override
  String get name => 'session_start';
  @override
  Map<String, Object> get params => {'workspace_type': _code(workspace)};
}

final class SessionEnded extends AnalyticsEvent {
  final WorkspaceKind workspace;
  final Duration duration;
  final int turns;
  const SessionEnded(this.workspace, {required this.duration, required this.turns});
  @override
  String get name => 'session_end';
  @override
  Map<String, Object> get params => {
    'workspace_type': _code(workspace),
    'duration_bucket': durationBucket(duration),
    'turn_count_bucket': countBucket(turns),
  };
}

enum TurnOutcome { reply, ignore, invalid, error }

final class TutorTurn extends AnalyticsEvent {
  final TurnOutcome outcome;
  final Duration latency;
  final int videoCount;
  final String modelRole;
  const TutorTurn({required this.outcome, required this.latency, required this.videoCount, required this.modelRole});
  @override
  String get name => 'tutor_turn';
  @override
  Map<String, Object> get params => {
    'outcome': _code(outcome),
    'latency_bucket': latencyBucket(latency),
    'video_count': videoCount.clamp(0, 50),
    'model_role': modelRole,
  };
}

final class ModelFallbackEvent extends AnalyticsEvent {
  final String role;
  final String reason;
  const ModelFallbackEvent({required this.role, required this.reason});
  @override
  String get name => 'model_fallback';
  @override
  Map<String, Object> get params => {'role': role, 'reason': reason};
}

enum CreditOutcome { ok, insufficientCredits, dailyCap, offline, declined, deferred, rejected, error }

final class CreditPreflight extends AnalyticsEvent {
  final String role;
  final int maxCostMicro;
  final CreditOutcome outcome;
  const CreditPreflight({required this.role, required this.maxCostMicro, required this.outcome});
  @override
  String get name => 'credit_preflight';
  @override
  Map<String, Object> get params => {'role': role, 'cost_bucket': costBucket(maxCostMicro), 'outcome': _code(outcome)};
}

final class CreditSettle extends AnalyticsEvent {
  final String role;
  final int chargedMicro;
  final CreditOutcome outcome;
  final String? errorCode;
  final String? requestId;
  const CreditSettle({
    required this.role,
    required this.chargedMicro,
    required this.outcome,
    this.errorCode,
    this.requestId,
  });
  @override
  String get name => 'credit_settle';
  @override
  Map<String, Object> get params => {
    'role': role,
    'cost_bucket': costBucket(chargedMicro),
    'outcome': _code(outcome),
    'error_code': ?errorCode,
    'request_id': ?requestId,
  };
}

final class CreditLow extends AnalyticsEvent {
  final WorkspaceKind workspace;
  const CreditLow(this.workspace);
  @override
  String get name => 'credit_low';
  @override
  Map<String, Object> get params => {'workspace_type': _code(workspace)};
}

final class CreditExhausted extends AnalyticsEvent {
  final WorkspaceKind workspace;
  const CreditExhausted(this.workspace);
  @override
  String get name => 'credit_exhausted';
  @override
  Map<String, Object> get params => {'workspace_type': _code(workspace)};
}

enum DownloadPhase { start, complete, failed }

final class DownloadEvent extends AnalyticsEvent {
  final DownloadPhase phase;

  /// The Model_Pack file id from Remote_Config, not a file name of the user.
  final String file;
  final int sizeBytes;
  final String? errorCode;
  const DownloadEvent(this.phase, {required this.file, required this.sizeBytes, this.errorCode});
  @override
  String get name => 'download_${_code(phase)}';
  @override
  Map<String, Object> get params => {'file': file, 'size_bucket': sizeBucket(sizeBytes), 'error_code': ?errorCode};
}

final class CapabilityProbe extends AnalyticsEvent {
  final String feature;
  final String result;
  final bool selfTest;
  const CapabilityProbe({required this.feature, required this.result, this.selfTest = false});
  @override
  String get name => selfTest ? 'self_test' : 'capability_probe';
  @override
  Map<String, Object> get params => {'feature': feature, 'result': result};
}

final class ConfigInvalid extends AnalyticsEvent {
  final String section;
  const ConfigInvalid(this.section);
  @override
  String get name => 'config_invalid';
  @override
  Map<String, Object> get params => {'section': section};
}

final class CompanionRun extends AnalyticsEvent {
  final String tool;
  final String producedBy;
  final String outcome;
  const CompanionRun({required this.tool, required this.producedBy, required this.outcome});
  @override
  String get name => 'companion_run';
  @override
  Map<String, Object> get params => {'tool': tool, 'produced_by': producedBy, 'outcome': outcome};
}

enum SearchKind { semantic, keyword }

final class SearchEvent extends AnalyticsEvent {
  final SearchKind kind;
  final int results;
  const SearchEvent(this.kind, this.results);
  @override
  String get name => 'search';
  @override
  Map<String, Object> get params => {'kind': _code(kind), 'result_count_bucket': countBucket(results)};
}

/// An error as a code (the web reports errors this way; native platforms use Crashlytics as well).
final class AppErrorEvent extends AnalyticsEvent {
  final String code;
  final String area;
  final String? requestId;
  const AppErrorEvent({required this.code, required this.area, this.requestId});
  @override
  String get name => 'app_error';
  @override
  Map<String, Object> get params => {'code': code, 'area': area, 'request_id': ?requestId};
}

/// The parameters each event may carry. Validation is the gate in front of the Analytics SDK.
abstract final class AnalyticsCatalog {
  static const Map<String, Set<String>> params = {
    'screen_view': {'screen'},
    'session_start': {'workspace_type'},
    'session_end': {'workspace_type', 'duration_bucket', 'turn_count_bucket'},
    'tutor_turn': {'outcome', 'latency_bucket', 'video_count', 'model_role'},
    'model_fallback': {'role', 'reason'},
    'credit_preflight': {'role', 'cost_bucket', 'outcome'},
    'credit_settle': {'role', 'cost_bucket', 'outcome', 'error_code', 'request_id'},
    'credit_low': {'workspace_type'},
    'credit_exhausted': {'workspace_type'},
    'download_start': {'file', 'size_bucket', 'error_code'},
    'download_complete': {'file', 'size_bucket', 'error_code'},
    'download_failed': {'file', 'size_bucket', 'error_code'},
    'capability_probe': {'feature', 'result'},
    'self_test': {'feature', 'result'},
    'config_invalid': {'section'},
    'companion_run': {'tool', 'produced_by', 'outcome'},
    'search': {'kind', 'result_count_bucket'},
    'app_error': {'code', 'area', 'request_id'},
  };

  /// User properties allowed (Requirement 36.5).
  static const Set<String> userProperties = {'role', 'flavor', 'locale', 'workspace_type', 'app_version'};

  /// Null when [event] is in the catalogue and every value is a code, a Request_Id or a small integer.
  static String? validate(AnalyticsEvent event) {
    final allowed = params[event.name];
    if (allowed == null) return 'unknown_event';
    for (final MapEntry(:key, :value) in event.params.entries) {
      if (!allowed.contains(key)) return 'unknown_param';
      final ok = switch (value) {
        int v => v >= 0 && v <= 1000000,
        String v when key == 'request_id' => kRequestIdPattern.hasMatch(v),
        String v when key == 'screen' => kRoutePattern.hasMatch(v) && v.length <= 100,
        String v => kCodePattern.hasMatch(v),
        _ => false,
      };
      if (!ok) return 'invalid_value';
    }
    return null;
  }

  static bool validUserProperty(String name, String? value) =>
      userProperties.contains(name) && (value == null || kCodePattern.hasMatch(value));
}
