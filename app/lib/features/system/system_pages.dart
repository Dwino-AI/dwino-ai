import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/capability/support_matrix.dart';
import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum BlockingKind { updateRequired, maintenance, unsupportedBrowser }

/// Update required, maintenance and unsupported browser. The guard leaves these screens by itself when the state
/// clears, so the only action is a retry that re-evaluates it.
class BlockingPage extends ConsumerWidget {
  final BlockingKind kind;
  const BlockingPage({super.key, required this.kind});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.system;
    final (icon, title, message) = switch (kind) {
      BlockingKind.updateRequired => (Icons.system_update_outlined, t.updateRequiredTitle, t.updateRequiredMessage),
      BlockingKind.maintenance => (Icons.construction_outlined, t.maintenanceTitle, t.maintenanceMessage),
      BlockingKind.unsupportedBrowser => (
        Icons.public_off_outlined,
        t.unsupportedBrowserTitle,
        t.unsupportedBrowserMessage,
      ),
    };
    return _CenteredPage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Heading(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: DwinoSpacing.lg),
          EmptyState(icon: icon, message: message, actionLabel: t.reload, onAction: () => context.go(AppPaths.root)),
          if (kind == BlockingKind.unsupportedBrowser) ...[
            if (ref.watch(browserVerdictProvider) case BrowserUnsupported(:final browser, :final version)) ...[
              const SizedBox(height: DwinoSpacing.md),
              Text(t.detectedBrowser(browser: _title(browser), version: version)),
            ],
            const SizedBox(height: DwinoSpacing.xl),
            _Heading(t.minimumVersionsTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: DwinoSpacing.sm),
            // Versions come from Remote_Config (`browserSupport`); they are shown, never used to pick features.
            for (final v in SupportMatrix.minimumVersions(ref.watch(browserSupportConfigProvider)))
              Text(t.minimumVersion(browser: _title(v.browser), version: v.version)),
          ],
        ],
      ),
    );
  }
}

String _title(String name) => name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);

/// No access and not found. Neither says anything about the resource (Requirement 3.15).
class NoAccessPage extends StatelessWidget {
  final bool notFound;
  const NoAccessPage({super.key, this.notFound = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.system;
    return _CenteredPage(
      child: EmptyState(
        icon: notFound ? Icons.search_off_outlined : Icons.lock_outline,
        message: notFound ? t.notFoundMessage : t.noAccessMessage,
        actionLabel: t.goHome,
        onAction: () => context.go(AppPaths.root),
      ),
    );
  }
}

/// Placeholder for screens of later tasks.
class NotAvailableYet extends StatelessWidget {
  const NotAvailableYet({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: EmptyState(icon: Icons.hourglass_empty, message: context.tr.system.notAvailableYet),
  );
}

class _CenteredPage extends StatelessWidget {
  final Widget child;
  const _CenteredPage({required this.child});

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: Center(
        child: ContentFrame(maxWidth: 560, padding: const EdgeInsets.all(DwinoSpacing.xl), child: child),
      ),
    );
    return Scaffold(body: context.isSpooky ? SpookyBackdrop(child: body) : body);
  }
}

/// A heading: the glowing, scratched [SpookyHeading] in the Spooky_Style, the plain text otherwise.
class _Heading extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const _Heading(this.text, {this.style});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: context.isSpooky ? SpookyHeading(text, style: style) : Text(text, style: style),
  );
}
