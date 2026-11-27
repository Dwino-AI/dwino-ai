import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/features/account/account_page.dart';
import 'package:dwino_ai/features/account/account_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Progress of an account deletion run. The same view serves the confirmation flow and the resume at start.
class DeletionProgressView extends ConsumerStatefulWidget {
  final Stream<DeletionProgress> Function() start;
  final VoidCallback? onFinished;
  const DeletionProgressView({super.key, required this.start, this.onFinished});
  @override
  ConsumerState<DeletionProgressView> createState() => _DeletionProgressViewState();
}

class _DeletionProgressViewState extends ConsumerState<DeletionProgressView> {
  DeletionProgress? _progress;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run() {
    setState(() => _error = null);
    widget.start().listen(
      (p) {
        if (mounted) setState(() => _progress = p);
        if (p.phase == DeletionPhase.done) widget.onFinished?.call();
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = e);
      },
    );
  }

  bool get _needsSignIn =>
      _error is FirebaseAuthException && (_error as FirebaseAuthException).code == 'requires-recent-login';

  Future<void> _reauthenticate() async {
    final ok = await AdaptiveSheet.show<bool>(
      context: context,
      title: context.tr.account.reauthTitle,
      builder: (_) => ReauthSheet(methods: reauthMethods(ref)),
    );
    if (ok == true && mounted) _run();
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
          if (context.isSpooky)
            // A small candle sways beside the gothic title while the account is cleared away.
            Row(
              children: [
                const ExcludeSemantics(child: SpookyFlame(size: 28)),
                const SizedBox(width: DwinoSpacing.sm),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: SpookyHeading(t.deletingTitle, style: theme.textTheme.titleLarge),
                  ),
                ),
              ],
            )
          else
            Semantics(header: true, child: Text(t.deletingTitle, style: theme.textTheme.titleLarge)),
          const SizedBox(height: DwinoSpacing.md),
          Text(
            _error == null ? t.deletingMessage : (_needsSignIn ? t.reauthMessage : t.deleteFailed),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: DwinoSpacing.xl),
          if (_error != null)
            _needsSignIn
                ? PrimaryButton(label: t.reauthTitle, icon: Icons.lock_outline, onPressed: _reauthenticate)
                : SecondaryButton(label: context.tr.common.retry, icon: Icons.refresh, onPressed: _run)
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
