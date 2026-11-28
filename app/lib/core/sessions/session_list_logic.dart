// Pure logic of the session list (Requirement 18.4, Property 47). Pure Dart.
import 'dart:typed_data';

import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';

/// One row. A session written by a newer app version is shown read-only with an update prompt.
class SessionItem {
  final String id;
  final String title;
  final DateTime? updatedAt;
  final Uint8List? thumbnail;
  final bool needsUpdate;

  /// The session has a Session_Summary, which is the persisted `processed` state (Requirement 55).
  final bool hasSummary;

  /// The session has at least one event, so it has something to summarize. Same rule as the automatic start on close.
  final bool hasTurn;

  const SessionItem({
    required this.id,
    required this.title,
    this.updatedAt,
    this.thumbnail,
    this.needsUpdate = false,
    this.hasSummary = false,
    this.hasTurn = false,
  });

  static SessionItem? from(Versioned<TutorSession> item) => switch (item) {
    Current<TutorSession>(:final value) => SessionItem(
      id: value.id,
      title: value.title,
      updatedAt: value.updatedAt,
      thumbnail: value.thumbnail,
      hasSummary: value.hasSummary,
      hasTurn: value.lastSeq > 0,
    ),
    Forward<TutorSession>(:final raw) => raw['id'] is String
        ? SessionItem(
            id: raw['id']! as String,
            title: raw['title'] is String ? raw['title']! as String : '',
            updatedAt: _timestamp(raw['updatedAt']),
            needsUpdate: true,
          )
        : null,
  };

  static DateTime? _timestamp(Object? value) {
    try {
      // Firestore `Timestamp` has `toDate()`; plain tests pass a DateTime.
      if (value is DateTime) return value;
      return (value as dynamic)?.toDate() as DateTime?;
    } catch (_) {
      return null;
    }
  }

  SessionItem copyWith({String? title}) => SessionItem(
    id: id,
    title: title ?? this.title,
    updatedAt: updatedAt,
    thumbnail: thumbnail,
    needsUpdate: needsUpdate,
    hasSummary: hasSummary,
    hasTurn: hasTurn,
  );
}

/// A row whose `updatedAt` is not set yet (a pending server timestamp) is the newest.
int compareSessions(SessionItem a, SessionItem b) {
  final x = a.updatedAt, y = b.updatedAt;
  if (x == null && y == null) return a.id.compareTo(b.id);
  if (x == null) return -1;
  if (y == null) return 1;
  final byTime = y.compareTo(x);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

/// Appends [page] to [existing], replaces rows that appear again and keeps the list ordered newest first.
List<SessionItem> mergeSessionPage(List<SessionItem> existing, List<SessionItem> page) {
  final byId = {for (final s in existing) s.id: s};
  for (final s in page) {
    byId[s.id] = s;
  }
  return byId.values.toList()..sort(compareSessions);
}

/// A title the Student may save: trimmed, 1 to 120 characters, no control characters (Requirement 18.6).
String? validSessionTitle(String input) {
  final cleaned = input.replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), '').trim();
  return cleaned.isEmpty || cleaned.length > 120 ? null : cleaned;
}

enum DayLabel { today, yesterday, other }

/// Which day label a time gets, in the device's local calendar.
DayLabel dayLabelOf(DateTime time, DateTime now) {
  final t = time.toLocal(), n = now.toLocal();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  return diff == 0
      ? DayLabel.today
      : diff == 1
      ? DayLabel.yesterday
      : DayLabel.other;
}
