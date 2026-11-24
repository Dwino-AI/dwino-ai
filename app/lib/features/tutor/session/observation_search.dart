// The Tutor's `search_session_observations` tool over the Retrieval_Index (Requirement 25.9, 26, design "Observation
// search"). A text query goes to the index (semantic when available, keyword otherwise) with the Workspace, the
// observation kind and the date range as SQL filters. A date-only query scans the session list by `updatedAt`.
import 'package:dwino_ai/core/data/converters/versioned.dart';
import 'package:dwino_ai/core/data/models/session_models.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/sync/sync_sources.dart';
import 'package:dwino_ai/features/tutor/session/tutor_session_controller.dart';

/// How many results one search returns, and how many session pages a date-only scan reads at most.
const int kObservationSearchLimit = 10;
const int kObservationScanPages = 8;

class SessionObservationSearch implements ObservationSearch {
  final Future<RetrievalService?> Function() service;

  /// One page of the sessions of this Workspace, newest update first (the session list query).
  final Future<Page<Versioned<TutorSession>>> Function(PageCursor? after) listPage;
  final String workspaceId;

  /// The open session never matches itself: the Tutor already has its observation.
  final String excludeSessionId;

  SessionObservationSearch({
    required this.service,
    required this.listPage,
    required this.workspaceId,
    required this.excludeSessionId,
  });

  /// `from` and `to` are dates; both days count in full.
  static DateTime _startOfDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  static DateTime _endOfDay(DateTime d) => DateTime.utc(d.year, d.month, d.day, 23, 59, 59, 999, 999);

  @override
  Future<List<ObservationHit>> search({String? query, DateTime? from, DateTime? to}) async {
    final start = from == null ? null : _startOfDay(from);
    final end = to == null ? null : _endOfDay(to);
    final text = query?.trim() ?? '';
    if (text.isNotEmpty) return _byContent(text, start, end);
    if (start != null || end != null) return _byDate(start, end);
    return const [];
  }

  Future<List<ObservationHit>> _byContent(String text, DateTime? from, DateTime? to) async {
    final svc = await service();
    if (svc == null) return const [];
    final results = await svc.search(
      text,
      // A Tutor tool call: keyword fallback is silent and never sets the once-per-device flag (Requirement 2.17).
      origin: SearchOrigin.agent,
      filter: SearchFilter(workspaceId: workspaceId, kinds: const {IndexKind.observation}, from: from, to: to),
      limit: kObservationSearchLimit + 1,
    );
    final out = <ObservationHit>[];
    for (final hit in results.hits) {
      if (hit.docId == sessionDocId(excludeSessionId)) continue;
      // The whole observation (at most two chunks), not only the chunk that matched.
      final chunks = await svc.index.chunkTexts(hit.docId);
      out.add(ObservationHit(hit.date, chunks.isEmpty ? hit.text : chunks.join(' ')));
      if (out.length == kObservationSearchLimit) break;
    }
    return out;
  }

  Future<List<ObservationHit>> _byDate(DateTime? from, DateTime? to) async {
    final out = <ObservationHit>[];
    PageCursor? cursor;
    for (var page = 0; page < kObservationScanPages; page++) {
      final result = await listPage(cursor);
      var reachedOlder = false;
      for (final item in result.items) {
        final s = item.valueOrNull;
        final at = s?.updatedAt;
        if (s == null || at == null) continue;
        if (from != null && at.isBefore(from)) {
          reachedOlder = true;
          continue;
        }
        if (to != null && at.isAfter(to)) continue;
        if (s.id == excludeSessionId || s.observation.trim().isEmpty) continue;
        out.add(ObservationHit(at, s.observation.trim()));
        if (out.length == kObservationSearchLimit) return out;
      }
      cursor = result.next;
      // The list is newest first, so the first session before `from` ends the scan.
      if (reachedOlder || cursor == null) break;
    }
    return out;
  }
}
