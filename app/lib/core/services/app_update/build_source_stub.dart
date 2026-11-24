import 'package:dwino_ai/core/services/app_update/update_logic.dart';

/// Native builds have no deployed web build to compare with.
Future<BuildIdentity?> readDeployedBuild() async => null;

void reloadApp() {}
