// Search over the Student's own sessions, summaries and tool results (Requirement 33). Keyword search always works;
// semantic search appears where it is possible and the Student has the model. Results are the top 10 with the way
// each was found (Requirement 33.11).
import 'dart:async';

import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/search/index_types.dart';
import 'package:dwino_ai/core/search/retrieval_service.dart';
import 'package:dwino_ai/core/search/search_providers.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/search/semantic_status.dart';
import 'package:dwino_ai/core/search/sync/sync_sources.dart';
import 'package:dwino_ai/core/services/telemetry/analytics_events.dart' as analytics;
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:dwino_ai/core/state/device_preferences.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/features/models/embedding_model_card.dart';
import 'package:dwino_ai/features/models/native_app_hint.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

class SearchPage extends ConsumerStatefulWidget {
  final String workspaceId;
  const SearchPage({super.key, required this.workspaceId});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  static const Duration _debounce = Duration(milliseconds: 300);

  final _controller = TextEditingController();
  Timer? _timer;
  Set<IndexKind> _kinds = {};
  int _run = 0;
  String _searched = '';
  bool _loading = false;
  bool _failed = false;
  SearchResults? _results;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(_debounce, _search);
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    final run = ++_run;
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final service = await ref.read(retrievalServiceProvider.future);
      final results =
          await service?.search(
            query,
            origin: SearchOrigin.user,
            filter: SearchFilter(workspaceId: widget.workspaceId, kinds: _kinds.isEmpty ? null : _kinds),
            limit: kSearchResultLimit,
          ) ??
          const SearchResults([], MatchKind.keyword);
      if (!mounted || run != _run) return;
      ref
          .read(analyticsServiceProvider)
          .log(
            analytics.SearchEvent(
              results.match == MatchKind.semantic ? analytics.SearchKind.semantic : analytics.SearchKind.keyword,
              results.hits.length,
            ),
          );
      setState(() {
        _results = results;
        _searched = query;
        _loading = false;
      });
    } on Object {
      if (!mounted || run != _run) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  String _kindLabel(Translations t, IndexKind kind) => switch (kind) {
    IndexKind.observation => t.search.kindObservation,
    IndexKind.summary => t.search.kindSummary,
    IndexKind.companion => t.search.kindCompanion,
  };

  /// The session a hit belongs to, or null for a result that has none (a Companion tool result).
  String? _sessionIdOf(SearchHit hit) {
    for (final prefix in [sessionDocId(''), summaryDocId('')]) {
      if (hit.docId.startsWith(prefix) && hit.docId.length > prefix.length) return hit.docId.substring(prefix.length);
    }
    return null;
  }

  Future<void> _openHit(SearchHit hit) async {
    final t = context.tr;
    final sessionId = _sessionIdOf(hit);
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: DialogTitle(_kindLabel(t, hit.kind)),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(child: SelectableText(hit.text)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.common.close)),
          if (sessionId != null)
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.search.openSession)),
        ],
      ),
    );
    if (open == true && mounted && sessionId != null) {
      await context.push(AppPaths.session(hit.workspaceId, sessionId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final theme = Theme.of(context);
    final status = ref.watch(semanticSearchStatusProvider);
    final locale = Localizations.localeOf(context).toString();
    return ContentFrame(
      child: ListView(
        padding: const EdgeInsets.all(DwinoSpacing.lg),
        children: [
          Semantics(
            header: true,
            child: context.isSpooky
                ? SpookyHeading(t.search.title, style: theme.textTheme.headlineSmall)
                : Text(t.search.title, style: theme.textTheme.headlineSmall),
          ),
          const SizedBox(height: DwinoSpacing.md),
          const NativeAppHint(),
          _SemanticOffer(status: status),
          TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: t.search.fieldLabel,
              prefixIcon: const Icon(Symbols.search),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: t.search.clear,
                      icon: const Icon(Symbols.close),
                      onPressed: () {
                        _controller.clear();
                        unawaited(_search());
                      },
                    ),
            ),
            onChanged: (_) {
              setState(() {});
              _schedule();
            },
            onSubmitted: (_) => unawaited(_search()),
          ),
          const SizedBox(height: DwinoSpacing.md),
          Wrap(
            spacing: DwinoSpacing.sm,
            children: [
              for (final kind in IndexKind.values)
                FilterChip(
                  label: Text(_kindLabel(t, kind)),
                  selected: _kinds.contains(kind),
                  onSelected: (on) {
                    setState(() => _kinds = {..._kinds}..toggle(kind, on));
                    unawaited(_search());
                  },
                ),
            ],
          ),
          const SizedBox(height: DwinoSpacing.lg),
          _body(context, t, locale),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, Translations t, String locale) {
    if (_failed) {
      return ErrorState(message: t.search.failed, onRetry: () => unawaited(_search()));
    }
    final results = _results;
    if (_loading && results == null) return const SkeletonList(itemCount: 3);
    if (results == null) return EmptyState(icon: Symbols.search, message: t.search.prompt);
    if (results.hits.isEmpty) {
      return EmptyState(
        icon: Symbols.search_off,
        message: t.search.noResults(query: _searched),
      );
    }
    final label = results.match == MatchKind.semantic ? t.search.matchSemantic : t.search.matchKeyword;
    final spooky = context.isSpooky;
    Widget row(SearchHit hit) => Semantics(
      container: true,
      child: ListRow(
        title: hit.text.length > 160 ? '${hit.text.substring(0, 160)}…' : hit.text,
        // The snippet is long text, so it stays in the plain face.
        titleStyle: spooky ? Theme.of(context).textTheme.bodyLarge : null,
        subtitle: '${_kindLabel(t, hit.kind)} · ${DateFormat.yMMMd(locale).format(hit.date.toLocal())}',
        trailing: Chip(label: Text(label)),
        onTap: () => unawaited(_openHit(hit)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, hit) in results.hits.indexed)
          spooky
              ? SpookyCard(index: index, child: row(hit))
              : Padding(
                  padding: const EdgeInsets.only(bottom: DwinoSpacing.sm),
                  child: SectionCard(child: row(hit)),
                ),
      ],
    );
  }
}

extension on Set<IndexKind> {
  void toggle(IndexKind kind, bool on) => on ? add(kind) : remove(kind);
}

/// The download offer while semantic search is possible but the model is missing, without blocking keyword search
/// (Requirement 33.13).
class _SemanticOffer extends ConsumerWidget {
  final SemanticStatus status;
  const _SemanticOffer({required this.status});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.search;
    switch (status) {
      case SemanticStatus.modelMissing || SemanticStatus.downloading:
        return Padding(
          padding: const EdgeInsets.only(bottom: DwinoSpacing.lg),
          child: SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.offerTitle, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: DwinoSpacing.xs),
                Text(t.offerMessage),
                const SizedBox(height: DwinoSpacing.md),
                const EmbeddingModelCard(),
              ],
            ),
          ),
        );
      case SemanticStatus.optedOut:
        return Padding(
          padding: const EdgeInsets.only(bottom: DwinoSpacing.lg),
          child: StatusBanner(
            message: t.optedOut,
            actionLabel: t.turnOn,
            onAction: () => unawaited(ref.read(devicePreferencesControllerProvider.notifier).setSemanticSearch(true)),
          ),
        );
      case SemanticStatus.checking || SemanticStatus.couldNotVerify:
        return Padding(
          padding: const EdgeInsets.only(bottom: DwinoSpacing.lg),
          child: StatusBanner(message: status == SemanticStatus.checking ? t.checking : t.couldNotVerify),
        );
      case SemanticStatus.verifying || SemanticStatus.ready || SemanticStatus.unavailable:
      case SemanticStatus.nativeAppRecommended:
        return const SizedBox.shrink();
    }
  }
}
