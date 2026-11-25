import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:dwino_ai/features/account/account_page.dart';
import 'package:dwino_ai/features/settings/inference_settings.dart';
import 'package:dwino_ai/features/settings/model_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings: account, where AI runs, and voice and downloads.
class SettingsPage extends ConsumerWidget {
  final String? section;
  const SettingsPage({super.key, this.section});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.nav;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.settings),
        leading: IconAction(
          icon: Icons.arrow_back,
          tooltip: context.tr.common.close,
          onPressed: () => context.go(section == null ? AppPaths.root : AppPaths.settings),
        ),
      ),
      body: ContentFrame(
        maxWidth: 640,
        padding: const EdgeInsets.all(DwinoSpacing.lg),
        child: switch (section) {
          'account' => const AccountPage(),
          'inference' => const SingleChildScrollView(child: InferenceSettings()),
          'models' => const SingleChildScrollView(child: ModelSettings()),
          // Scrolls, so the list stays reachable at 200% text scale and on short windows (Requirement 39.3).
          _ => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(
                  child: ListRow(
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: t.account,
                    subtitle: t.accountDescription,
                    onTap: () => context.go('${AppPaths.settings}/account'),
                  ),
                ),
                const SizedBox(height: DwinoSpacing.lg),
                SectionCard(
                  child: Column(
                    children: [
                      ListRow(
                        leading: const Icon(Icons.memory_outlined),
                        title: t.inference,
                        subtitle: t.inferenceDescription,
                        onTap: () => context.go('${AppPaths.settings}/inference'),
                      ),
                      ListRow(
                        leading: const Icon(Icons.download_outlined),
                        title: t.models,
                        subtitle: t.modelsDescription,
                        onTap: () => context.go('${AppPaths.settings}/models'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DwinoSpacing.lg),
                SectionCard(
                  title: context.tr.theme.title,
                  child: const Align(alignment: AlignmentDirectional.centerStart, child: ThemeSetting()),
                ),
                const SizedBox(height: DwinoSpacing.lg),
                SectionCard(
                  child: ListRow(
                    leading: const Icon(Icons.logout),
                    title: t.signOut,
                    // The sign-out clean-up runs on the auth state change and the guard moves to the sign-in screen.
                    onTap: () => FirebaseAuth.instance.signOut(),
                  ),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}
