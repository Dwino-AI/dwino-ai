import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/capability/browser/browser_parser.dart' show WebkitPlatform;
import 'package:dwino_ai/core/capability/browser/browser_providers.dart';
import 'package:dwino_ai/core/capability/browser/browser_verdict.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The message that explains why tutor sessions are unavailable in this browser, or null when they are available.
/// Only WebKit below the Safari minimum (WebCodecs audio encoding) is affected (Requirements 2.7, 2.7a).
String? tutorUnavailableMessage(WidgetRef ref, Translations t) {
  final verdict = ref.read(browserVerdictProvider);
  if (verdict is! BrowserWebkitTutorUnavailable) return null;
  return switch (verdict.platform) {
    WebkitPlatform.ios => t.capability.tutorUnavailableIos,
    WebkitPlatform.macos => t.capability.tutorUnavailableMacos,
  };
}

/// Tells the user why a tutor session can't be created or opened, with the app suggestion.
Future<void> showTutorUnavailableDialog(BuildContext context, String message) {
  final t = context.tr;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      constraints: BoxConstraints(maxWidth: 560),
      title: const DialogTitle(null),
      content: Text(message),
      actions: [TextAction(label: t.common.close, onPressed: () => Navigator.pop(ctx))],
    ),
  );
}

/// Replaces a tutor session screen reached directly (a deep link or a reload) on a browser without tutor support.
class TutorUnavailablePage extends StatelessWidget {
  final String message;
  const TutorUnavailablePage({super.key, required this.message});

  @override
  Widget build(BuildContext context) => EmptyState(icon: Icons.phone_iphone_outlined, message: message);
}
