import 'package:dwino_ai/core/design/spooky/spooky_widgets.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Shown in place of the router's child while the guard inputs load, so no screen flashes. It has its own
/// [Scaffold], no tap target and no navigation, and it is not a route: the router keeps the requested location.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final body = Center(
      child: Semantics(label: context.tr.common.loading, child: const CircularProgressIndicator()),
    );
    // Spooky: the drifting fog and embers sit behind the spinner. The look here is the Local_Copy (Requirement 2.3).
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: context.isSpooky ? SpookyBackdrop(child: body) : body,
    );
  }
}
