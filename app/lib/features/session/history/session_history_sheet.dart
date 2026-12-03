// The session history sheet (Requirement 54): the Student_Turns and Tutor replies of the session, read-only.
import 'dart:async';

import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/models/session_event.dart';
import 'package:dwino_ai/core/data/repositories/page.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/spooky/spooky_shapes.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/features/session/history/session_history.dart';
import 'package:dwino_ai/features/session/history/turn_video_player.dart';
import 'package:dwino_ai/features/session/session_upload_sheet.dart';
import 'package:dwino_ai/features/tutor/ai/tools.dart';
import 'package:dwino_ai/features/tutor/board/board_painters.dart';
import 'package:dwino_ai/features/tutor/board/model/elements.dart';
import 'package:dwino_ai/features/tutor/board/plot/plot_geometry.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Opens the history of [sessionId]. While it is open it reloads whenever [changes] notifies (a turn was sent or a
/// reply arrived).
Future<void> showSessionHistory(BuildContext context, {required String sessionId, Listenable? changes}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          children: [
            const Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: EdgeInsetsDirectional.only(end: DwinoSpacing.sm),
                child: SheetCloseButton(),
              ),
            ),
            Expanded(child: SessionHistoryList(sessionId: sessionId, changes: changes)),
          ],
        ),
      ),
    );

class SessionHistoryList extends ConsumerStatefulWidget {
  final String sessionId;
  final Listenable? changes;
  const SessionHistoryList({super.key, required this.sessionId, this.changes});

  @override
  ConsumerState<SessionHistoryList> createState() => _SessionHistoryListState();
}

class _SessionHistoryListState extends ConsumerState<SessionHistoryList> {
  List<HistoryEntry>? _entries;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.changes?.addListener(_reload);
    unawaited(_reload());
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_reload);
    super.dispose();
  }

  /// Reads every metadata page; a newer reload wins over an older one that finishes later.
  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final events = <SessionEvent>[];
      PageCursor? cursor;
      do {
        final page = await ref
            .read(eventRepositoryProvider)
            .metadataPage(widget.sessionId, after: cursor, limit: kMaxPageSize);
        events.addAll(page.items);
        cursor = page.next;
      } while (cursor != null);
      if (!mounted || generation != _generation) return;
      setState(() {
        _entries = historyOf(events);
        _failed = false;
      });
    } on Object {
      if (mounted && generation == _generation) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.history;
    final entries = _entries;
    final Widget body;
    if (entries == null && _failed) {
      body = ErrorState(message: t.loadFailed, onRetry: _reload);
    } else if (entries == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (entries.isEmpty) {
      body = EmptyState(icon: Symbols.history, message: t.empty);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, 0, DwinoSpacing.lg, DwinoSpacing.xl),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: DwinoSpacing.sm),
        itemBuilder: (context, i) => switch (entries[i]) {
          final StudentHistoryEntry e => _StudentTile(sessionId: widget.sessionId, entry: e),
          final TutorHistoryEntry e => _TutorTile(entry: e),
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DwinoSpacing.lg, 0, DwinoSpacing.lg, DwinoSpacing.sm),
          child: Semantics(header: true, child: Text(t.title, style: Theme.of(context).textTheme.titleMedium)),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  final IconData icon;
  final String who;
  final List<Widget> children;

  /// Tutor replies get the cut corner on the other side in the spooky look, so the two speakers read apart.
  final bool tutor;
  const _EntryTile({required this.icon, required this.who, required this.children, this.tutor = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: DwinoBoardChrome.gap),
          child: Icon(icon, color: c.textSecondary),
        ),
        const SizedBox(width: DwinoSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(who, style: Theme.of(context).textTheme.titleSmall),
              ...children,
            ],
          ),
        ),
      ],
    );
    if (!context.isSpooky) return row;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: c.surfaceRaised,
        shape: JaggedBorder(
          side: BorderSide(color: c.hairline),
          chamfer: 8,
          toothDepth: 4,
          cutRight: tutor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(DwinoSpacing.md, DwinoSpacing.md, DwinoSpacing.md, DwinoSpacing.lg),
        child: row,
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  final String sessionId;
  final StudentHistoryEntry entry;
  const _StudentTile({required this.sessionId, required this.entry});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.history;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final transcript = entry.transcript;
    final note = transcript != null
        ? null
        : !entry.hasSpeech
        ? t.drawingOnly
        : switch (entry.transcriptStatus) {
            TranscriptStatus.none || TranscriptStatus.pending => t.transcriptPending,
            _ => t.transcriptMissing,
          };
    return _EntryTile(
      icon: Symbols.person,
      who: t.you,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: DwinoSpacing.xs),
          child: transcript != null
              ? Text(transcript, style: text.bodyMedium)
              : Text(
                  note!,
                  style: text.bodySmall?.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                ),
        ),
        if (entry.uploads.isNotEmpty) ...[
          const SizedBox(height: DwinoSpacing.sm),
          Wrap(
            spacing: DwinoSpacing.sm,
            runSpacing: DwinoSpacing.sm,
            children: [for (final u in entry.uploads) SentFileChip(info: u)],
          ),
        ],
        const SizedBox(height: DwinoSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 333),
          child: TurnVideoPlayer(key: ValueKey('turn-video-${entry.seq}'), sessionId: sessionId, seq: entry.seq),
        ),
      ],
    );
  }
}

class _TutorTile extends StatelessWidget {
  final TutorHistoryEntry entry;
  const _TutorTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.history;
    return _EntryTile(
      icon: Symbols.auto_awesome,
      who: t.tutor,
      tutor: true,
      children: [
        for (final part in entry.parts)
          switch (part) {
            HistoryText(:final text) => Padding(
              padding: const EdgeInsets.only(top: DwinoSpacing.xs),
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
            ),
            final HistoryAction a => _ActionView(action: a),
          },
      ],
    );
  }
}

final PlotCache _plots = PlotCache(capacity: 16);

const double _plotDialogWidth = 560;
const double _plotDialogHeight = 360;

/// One board action: what was done, whether it worked, what was said with it, and what it put on the board.
class _ActionView extends StatelessWidget {
  final HistoryAction action;
  const _ActionView({required this.action});

  String _label(Translations t) => switch (action.name) {
    ToolNames.writeText => t.history.wroteText,
    ToolNames.writeMath => t.history.wroteMath,
    ToolNames.drawSvg => t.history.drewDiagram,
    ToolNames.plotFunction => t.history.plottedFunction,
    ToolNames.markLandmarks => t.history.markedLandmarks,
    ToolNames.editElement => t.history.editedElement,
    ToolNames.removeElement => t.history.removedElement,
    ToolNames.pointAt => t.history.pointedAt,
    ToolNames.focusViewport => t.history.movedView,
    _ => t.history.otherAction,
  };

  String? get _elementId => switch (action.action) {
    EditTutorElement(:final elementId) || RemoveTutorElement(:final elementId) => elementId,
    PointAt(:final elementId) => elementId,
    MarkLandmarks(:final targetId) => targetId,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tr;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final speech = action.speech;
    final content = _content(context);
    return Padding(
      padding: const EdgeInsets.only(top: DwinoSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                action.failed ? Symbols.error : Symbols.check_circle,
                size: 16,
                color: action.failed ? c.dangerText : c.successText,
                semanticLabel: action.failed ? t.history.failed : null,
              ),
              const SizedBox(width: DwinoSpacing.xs),
              Flexible(child: Text(_label(t), style: text.labelLarge)),
              if (_elementId != null) ...[
                const SizedBox(width: DwinoSpacing.sm),
                Flexible(
                  child: Text(
                    _elementId!,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ],
          ),
          if (speech != null) ...[
            const SizedBox(height: DwinoSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.text_to_speech, size: 14, color: c.textSecondary, semanticLabel: t.history.said),
                const SizedBox(width: DwinoSpacing.xs),
                Flexible(
                  child: Text(
                    speech,
                    style: text.bodySmall?.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ],
          if (content != null) ...[const SizedBox(height: DwinoSpacing.xs), content],
        ],
      ),
    );
  }

  Widget? _content(BuildContext context) {
    final c = context.colors;
    final palette = BoardInkPalette.of(c);
    final framed = BoxDecoration(
      color: c.boardPaper,
      border: Border.all(color: c.hairline),
      borderRadius: BorderRadius.circular(DwinoRadius.sm),
    );
    switch (action.action) {
      case WriteText(:final text, :final color):
        return Text(text, style: TextStyle(fontSize: 15, color: palette.of(color)));
      case WriteMath(:final latex, :final color):
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Math.tex(
            latex,
            mathStyle: MathStyle.display,
            textStyle: TextStyle(fontSize: 18, color: palette.of(color)),
            onErrorFallback: (_) => Text(latex, style: TextStyle(color: c.dangerText)),
          ),
        );
      case DrawSvg(:final svg):
        return Container(
          height: 160,
          width: double.infinity,
          decoration: framed,
          padding: const EdgeInsets.all(DwinoSpacing.xs),
          child: SvgPicture.string(svg, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        );
      case final PlotFunction p:
        final element = PlotElement(
          id: p.elementId,
          origin: Origin.tutor,
          rect: p.rect,
          expression: p.expression,
          xMin: p.xMin,
          xMax: p.xMax,
          yMin: p.yMin,
          yMax: p.yMax,
          argb: p.color.code,
        );
        final caption = 'f(x) = ${p.expression}';
        Widget plot() => _PlotView(element: element, color: palette.of(p.color));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(caption, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.textSecondary)),
            const SizedBox(height: DwinoSpacing.xs),
            Semantics(
              button: true,
              label: context.tr.history.enlargePlot,
              child: InkWell(
                onTap: () => _enlarge(context, caption, plot),
                borderRadius: BorderRadius.circular(DwinoRadius.sm),
                child: Container(
                  height: 200,
                  constraints: const BoxConstraints(maxWidth: 400),
                  decoration: framed,
                  child: plot(),
                ),
              ),
            ),
          ],
        );
      case MarkLandmarks(:final landmarks):
        return Text(landmarks.join(', '), style: Theme.of(context).textTheme.bodySmall);
      default:
        return null;
    }
  }

  void _enlarge(BuildContext context, String caption, Widget Function() plot) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(DwinoSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(caption, style: Theme.of(ctx).textTheme.titleMedium)),
                  IconAction(icon: Symbols.close, tooltip: ctx.tr.common.close, onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: DwinoSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _plotDialogWidth, maxHeight: _plotDialogHeight),
                child: AspectRatio(
                  aspectRatio: _plotDialogWidth / _plotDialogHeight,
                  child: InteractiveViewer(maxScale: 6, child: plot()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plot sampled again from its stored arguments, scaled into the space it is given.
class _PlotView extends StatelessWidget {
  final PlotElement element;
  final Color color;
  const _PlotView({required this.element, required this.color});

  @override
  Widget build(BuildContext context) {
    final geometry = _plots.get(element);
    if (geometry == null) return const SizedBox.shrink();
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: element.rect.width,
        height: element.rect.height,
        child: CustomPaint(painter: PlotPainter(geometry, color, context.colors.textPrimary)),
      ),
    );
  }
}
