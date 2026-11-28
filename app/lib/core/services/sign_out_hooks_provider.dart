import 'package:dwino_ai/core/services/sign_out_coordinator.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part '../../generated/core/services/sign_out_hooks_provider.g.dart';

/// Cleanup steps that features register for sign-out (for example the Retrieval_Index in task 33).
@Riverpod(keepAlive: true)
SignOutHooks signOutHooks(Ref ref) => SignOutHooks();
