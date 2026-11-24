import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';

/// Shown in place of the router's child while the guard inputs load, so no screen flashes. It has its own
/// [Scaffold], no tap target and no navigation, and it is not a route: the router keeps the requested location.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.surface,
    body: Center(
      child: Semantics(
        label: context.tr.common.loading,
        child: const CircularProgressIndicator(),
      ),
    ),
  );
}
