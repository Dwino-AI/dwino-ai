// The one guard in front of every way into a session (Requirement 55.16): a session with a running or waiting job
// shows the processing dialog instead of opening. The session tile and the redirect of the session route use it.
import 'dart:async';

import 'package:dwino_ai/core/routing/app_router.dart' show rootNavigatorKeyProvider;
import 'package:dwino_ai/core/sessions/processing/processing_types.dart';
import 'package:dwino_ai/core/sessions/processing/session_processing_providers.dart';
import 'package:dwino_ai/core/widgets/session_processing_dialog.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/core/sessions/processing/session_open_guard.g.dart';

class SessionOpenGuard {
  final Ref _ref;
  final Set<String> _showing = {};
  SessionOpenGuard(this._ref);

  /// True while [sessionId] has a running or waiting job. Jobs live only in the processing service, so before it is
  /// built there are none, and the check does not build it (and its repositories) from the router.
  bool isBlocked(String sessionId) =>
      _ref.read(sessionProcessingProvider.exists) &&
      !canOpenSession(sessionId, _ref.read(sessionProcessingProvider).jobs);

  /// Shows the dialog for [sessionId]. Cancel processing cancels the job (the same call as the status bar) and then
  /// runs [open]; Continue processing and a dismissal leave the session closed. [context] defaults to the root
  /// navigator, for callers without a widget (the route redirect). A second call for the same session while its
  /// dialog is up does nothing.
  Future<void> prompt(String sessionId, {required FutureOr<void> Function() open, BuildContext? context}) async {
    final ctx = context ?? _ref.read(rootNavigatorKeyProvider).currentContext;
    if (ctx == null || !ctx.mounted || !_showing.add(sessionId)) return;
    try {
      final jobs = _ref.read(sessionProcessingProvider).jobs;
      final title = jobs.where((j) => j.sessionId == sessionId).map((j) => j.title).firstOrNull ?? '';
      final cancel = await SessionProcessingDialog.show(ctx, title: title);
      if (!cancel) return;
      _ref.read(sessionProcessingProvider.notifier).cancel(sessionId);
      await open();
    } finally {
      _showing.remove(sessionId);
    }
  }
}

@Riverpod(keepAlive: true)
SessionOpenGuard sessionOpenGuard(Ref ref) => SessionOpenGuard(ref);
