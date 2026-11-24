import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/capability/user_agent_override.g.dart';

/// Test seam for the browser gate. Always null in production. A test overrides it with a user agent string: the
/// browser check then behaves as on the web with that user agent, so it can run on the Dart VM where `kIsWeb` is
/// false. The web adapter of the browser check reads it before `navigator.userAgent`.
@Riverpod(keepAlive: true)
String? userAgentOverride(Ref ref) => null;
