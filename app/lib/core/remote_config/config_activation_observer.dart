import 'package:dwino_ai/core/remote_config/remote_settings_service.dart';
import 'package:flutter/widgets.dart';

/// Activates a pending Remote_Config at the next screen transition. Add it to the router's observers.
class ConfigActivationObserver extends NavigatorObserver {
  final RemoteSettingsService _service;
  ConfigActivationObserver(this._service);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _service.activatePending();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _service.activatePending();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _service.activatePending();
}
