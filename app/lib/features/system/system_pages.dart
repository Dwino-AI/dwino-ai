import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/dwino_ai_logo.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum BlockingKind { updateRequired, maintenance, unsupportedBrowser }

/// Update required, maintenance and unsupported browser. The guard leaves these screens by itself when the state
/// clears, so the only action is a retry that re-evaluates it.
class BlockingPage extends StatelessWidget {
  final BlockingKind kind;
  const BlockingPage({super.key, required this.kind});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.system;
    final (icon, title, message) = switch (kind) {
      BlockingKind.updateRequired => (Icons.system_update_outlined, t.updateRequiredTitle, t.updateRequiredMessage),
      BlockingKind.maintenance => (Icons.construction_outlined, t.maintenanceTitle, t.maintenanceMessage),
      BlockingKind.unsupportedBrowser => (Icons.public_off_outlined, t.unsupportedBrowserTitle, t.unsupportedBrowserMessage),
    };
    return _CenteredPage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
          const SizedBox(height: DwinoSpacing.lg),
          EmptyState(icon: icon, message: message, actionLabel: t.reload, onAction: () => context.go(AppPaths.root)),
        ],
      ),
    );
  }
}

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

/// Shown over the router while the guard inputs are loading, so no screen flashes.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.surface,
    child: const Center(child: DwinoLogo()),
  );
}

/// Placeholder for screens of later tasks.
class NotAvailableYet extends StatelessWidget {
  const NotAvailableYet({super.key});

  @override
  Widget build(BuildContext context) =>
      Center(child: EmptyState(icon: Icons.hourglass_empty, message: context.tr.system.notAvailableYet));
}

class _CenteredPage extends StatelessWidget {
  final Widget child;
  const _CenteredPage({required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ContentFrame(maxWidth: 560, padding: const EdgeInsets.all(DwinoSpacing.xl), child: child),
      ),
    ),
  );
}
