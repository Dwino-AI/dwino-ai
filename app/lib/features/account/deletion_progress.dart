import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Progress of an account deletion run. The same view serves the confirmation flow and the resume at start.
class DeletionProgressView extends StatefulWidget {
  final Stream<DeletionProgress> Function() start;
  final VoidCallback? onFinished;
  const DeletionProgressView({super.key, required this.start, this.onFinished});
  @override
  State<DeletionProgressView> createState() => _DeletionProgressViewState();
}

class _DeletionProgressViewState extends State<DeletionProgressView> {
  DeletionProgress? _progress;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run() {
    setState(() => _failed = false);
    widget.start().listen(
      (p) {
        if (mounted) setState(() => _progress = p);
        if (p.phase == DeletionPhase.done) widget.onFinished?.call();
      },
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.account;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(DwinoSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(t.deletingTitle, style: theme.textTheme.titleLarge)),
          const SizedBox(height: DwinoSpacing.md),
          Text(_failed ? t.deleteFailed : t.deletingMessage, style: theme.textTheme.bodyMedium),
          const SizedBox(height: DwinoSpacing.xl),
          if (_failed)
            SecondaryButton(label: context.tr.common.retry, icon: Icons.refresh, onPressed: _run)
          else
            Semantics(
              liveRegion: true,
              label: context.tr.common.loading,
              child: LinearProgressIndicator(
                value: _progress == null ? null : _progress!.phase.index / (DeletionPhase.values.length - 1),
              ),
            ),
        ],
      ),
    );
  }
}
