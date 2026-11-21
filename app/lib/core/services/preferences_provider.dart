import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part '../../generated/core/services/preferences_provider.g.dart';

/// The key-value store, opened by `bootstrap()` and overridden at the root scope. Tests override it with
/// `SharedPreferences.setMockInitialValues`.
@Riverpod(keepAlive: true)
SharedPreferences sharedPreferences(Ref ref) =>
    throw StateError('sharedPreferencesProvider must be overridden by bootstrap()');
