import 'dart:async';
import 'dart:math';

import 'package:dwino_ai/core/data/repositories/config_repository.dart';
import 'package:dwino_ai/core/remote_config/last_valid_store.dart';
import 'package:dwino_ai/core/remote_config/remote_settings.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/utils/backoff.dart';

/// Fetches, validates and activates Remote_Config.
///
/// - Starts from the cached values, so the first frame needs no network call.
/// - A fetched configuration waits as *pending* and becomes current only at the next screen transition
///   ([activatePending]). Requests read [current] when they start and keep that immutable object.
/// - Each section resolves to the fetched value when valid, else the last valid value, else the default.
class RemoteSettingsService {
  /// Failed fetches back off exponentially with jitter, up to one hour.
  static const Backoff failureBackoff = Backoff(
    base: Duration(seconds: 5),
    cap: Duration(hours: 1),
    maxAttempts: 1 << 30,
  );

  final ConfigRepository _repository;
  final LastValidStore _store;
  final RemoteSettingsResolver _resolver;
  final Duration _minFetchInterval;
  final DateTime Function() _now;
  final Random _random;

  final _changes = StreamController<RemoteSettings>.broadcast();
  final _invalid = StreamController<ConfigSection>.broadcast();
  final Set<String> _reportedInvalid = {};
  StreamSubscription<Set<String>>? _updates;

  late RemoteSettings _current;
  ResolvedConfig? _pending;
  DateTime? _nextFetchAllowedAt;
  int _failures = 0;
  Future<bool>? _inFlight;

  RemoteSettingsService({
    required ConfigRepository repository,
    required LastValidStore store,
    required RemoteSettings defaults,
    required Duration minFetchInterval,
    DateTime Function()? now,
    Random? random,
  }) : _repository = repository, // ignore: prefer_initializing_formals
       _store = store, // ignore: prefer_initializing_formals
       _resolver = RemoteSettingsResolver(defaults),
       _minFetchInterval = minFetchInterval, // ignore: prefer_initializing_formals
       _now = now ?? DateTime.now,
       _random = random ?? Random() {
    _current = defaults;
  }

  /// The active configuration. Capture it when a request starts.
  RemoteSettings get current => _current;

  /// Emits when a fetched configuration is activated.
  Stream<RemoteSettings> get changes => _changes.stream;

  /// Emits the section name when a fetched section is malformed (once per distinct value).
  Stream<ConfigSection> get invalidSections => _invalid.stream;

  bool get hasPending => _pending != null;

  /// Applies the fetch settings and resolves from the values already cached on the device. No network call.
  Future<void> initialize() async {
    await _repository.configure(minimumFetchInterval: _minFetchInterval);
    _current = _resolve().settings;
  }

  ResolvedConfig _resolve() {
    final resolved = _resolver.resolve(fetched: (s) => _repository.getString(s.parameter), lastValid: _store.read);
    return resolved;
  }

  /// Fetches and validates. The result becomes current at the next [activatePending]. Returns whether the
  /// resolved configuration differs from the current one. Failures keep the current values and schedule a retry
  /// with exponential backoff and jitter (at most one hour).
  Future<bool> fetch({bool force = false}) {
    final running = _inFlight;
    if (running != null) return running;
    final allowedAt = _nextFetchAllowedAt;
    if (!force && allowedAt != null && _now().isBefore(allowedAt)) return Future.value(false);
    return _inFlight = _fetch().whenComplete(() => _inFlight = null);
  }

  Future<bool> _fetch() async {
    try {
      await _repository.fetchAndActivate();
    } catch (error, stack) {
      _failures++;
      _nextFetchAllowedAt = _now().add(failureBackoff.delay(_failures - 1, _random));
      AppLog.warning(LogCode.configFetchFailed, fields: {'failures': _failures});
      AppLog.error(LogCode.configFetchFailed, error: error, stackTrace: stack);
      return false;
    }
    _failures = 0;
    _nextFetchAllowedAt = _now().add(_minFetchInterval);

    final resolved = _resolve();
    for (final entry in resolved.newValid.entries) {
      await _store.write(entry.key, entry.value);
    }
    for (final section in resolved.invalid) {
      // Report the section name only, once per distinct malformed value.
      final key = '${section.name}:${_repository.getString(section.parameter).hashCode}';
      if (_reportedInvalid.add(key)) {
        _invalid.add(section);
        AppLog.warning(
          LogCode.configInvalid,
          detail: 'section ${section.name} is invalid',
          fields: {'section': section.index},
        );
      }
    }
    if (resolved.settings == _current) {
      _pending = null;
      return false;
    }
    _pending = resolved;
    return true;
  }

  /// Makes a pending configuration current. Call it at screen transitions, never in the middle of a request.
  bool activatePending() {
    final pending = _pending;
    if (pending == null) return false;
    _pending = null;
    if (pending.settings == _current) return false;
    _current = pending.settings;
    _changes.add(_current);
    return true;
  }

  /// Fetches when the minimum interval has passed (call when the app returns to the foreground).
  Future<bool> onForeground() => fetch();

  /// Starts listening to real-time updates (native platforms), which trigger a fetch.
  void listenForUpdates() {
    _updates ??= _repository.updatedKeys.listen((_) => fetch(force: true), onError: (_) {});
  }

  Future<void> dispose() async {
    await _updates?.cancel();
    await _changes.close();
    await _invalid.close();
  }
}
