// ignore_for_file: prefer_initializing_formals
// Records a model fallback on the session: a `system` event and the session's `fallbacks` map (Requirement 31.6,
// 18.3). The Analytics_Event is sent by the cloud client provider.
import 'dart:async';

import 'package:dwino_ai/core/ai/cloud_client.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/session_repository.dart';
import 'package:dwino_ai/features/tutor/session/session_event_writer.dart';

class FallbackRecorder {
  final String sessionId;
  final SessionEventWriter _writer;
  final SessionRepository _sessions;
  final String Function(ModelFallback fallback)? _modelIdOf;
  final Set<String> _seen = {};
  StreamSubscription<ModelFallback>? _sub;

  /// [modelIdOf] gives the identifier of the model now serving `fallback.to`.
  FallbackRecorder({
    required this.sessionId,
    required SessionEventWriter writer,
    required SessionRepository sessions,
    required Stream<ModelFallback> fallbacks,
    String Function(ModelFallback fallback)? modelIdOf,
  }) : _writer = writer,
       _sessions = sessions,
       _modelIdOf = modelIdOf {
    _sub = fallbacks.where((f) => f.sessionId == null || f.sessionId == sessionId).listen(_record);
  }

  void _record(ModelFallback f) {
    // The client repeats the notice on every call that uses the fallback; one record per switch is enough.
    if (!_seen.add(f.eventCode)) return;
    unawaited(
      _writer
          .append([
            [EventPayload.system(code: f.eventCode)],
          ])
          .acked
          .catchError((Object _) {}),
    );
    final to = f.to;
    if (to != null) {
      final modelId = _modelIdOf?.call(f);
      if (modelId != null) {
        unawaited(_sessions.recordFallback(sessionId, f.role.wire, modelId).catchError((Object _) {}));
      }
    }
  }

  Future<void> dispose() async => _sub?.cancel();
}
