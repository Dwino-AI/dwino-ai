import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/features/account/deletion_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shown instead of every other screen while a deletion is pending: at start after an interruption, and on every
/// device that sees the marker (Requirement 6.4, 6.5). When the Auth user is gone the guard moves to sign-in.
class AccountDeletingPage extends ConsumerWidget {
  const AccountDeletingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);
    return Scaffold(
      body: SafeArea(
        child: ContentFrame(
          maxWidth: 480,
          child: Center(
            child: uid == null
                ? const SizedBox.shrink()
                : DeletionProgressView(start: () => ref.read(accountDeletionServiceProvider).run(uid: uid)),
          ),
        ),
      ),
    );
  }
}
