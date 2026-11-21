import 'package:dwino_ai/core/config/app_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/config/app_config_provider.g.dart';

/// Flavor constants. Overridden at the root `ProviderScope` by `bootstrap()`.
@Riverpod(keepAlive: true)
AppConfig appConfig(Ref ref) => throw StateError('appConfigProvider must be overridden by bootstrap()');

/// Facts that bootstrap established and that screens may need to react to.
class BootstrapState {
  /// False when App Check could not be activated; Firebase calls would then be rejected in enforced flavors.
  final bool appCheckActive;
  const BootstrapState({required this.appCheckActive});
}

@Riverpod(keepAlive: true)
BootstrapState bootstrapState(Ref ref) => throw StateError('bootstrapStateProvider must be overridden by bootstrap()');
