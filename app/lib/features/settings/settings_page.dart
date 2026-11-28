import 'dart:async';

import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/processing_preferences.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/routing/paths.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/theme_switcher.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:dwino_ai/features/account/account_page.dart';
import 'package:dwino_ai/features/settings/inference_settings.dart';
import 'package:dwino_ai/features/settings/memory_settings.dart';
import 'package:dwino_ai/features/settings/model_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings: account, where AI runs, voice and downloads, tutor memory and theme. A destination of the navigation
/// shell, so the navigation stays in place; a section shows a back button to the list.
class SettingsPage extends ConsumerWidget {
  final String? section;
  const SettingsPage({super.key, this.section});

  static const _sections = {'account', 'inference', 'models', 'memory'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.nav;
    final (title, Widget body) = switch (section) {
      'account' => (t.account, const AccountPage()),
      'inference' => (t.inference, const SingleChildScrollView(child: InferenceSettings())),
      'models' => (t.models, const SingleChildScrollView(child: ModelSettings())),
      'memory' => (t.memory, const SingleChildScrollView(child: MemorySettings())),
      // Scrolls, so the list stays reachable at 200% text scale and on short windows (Requirement 39.3).
      _ => (t.settings, const SingleChildScrollView(child: _SettingsList())),
    };
    final isSection = _sections.contains(section);
    return ContentFrame(
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DwinoSpacing.sm, DwinoSpacing.sm, DwinoSpacing.lg, 0),
            child: Row(
              children: [
                if (isSection)
                  IconAction(icon: Icons.arrow_back, tooltip: t.back, onPressed: () => context.go(AppPaths.settings))
                else
                  const SizedBox(width: DwinoSpacing.sm),
                const SizedBox(width: DwinoSpacing.xs),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.all(DwinoSpacing.lg), child: body),
          ),
        ],
      ),
    );
  }
}

/// The automatic session processing switch (Requirement 55.15).
class _AutoProcessCard extends ConsumerWidget {
  const _AutoProcessCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.settings;
    return SectionCard(
      spookyIndex: 1,
      title: t.autoProcessTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.autoProcessDescription, style: Theme.of(context).textTheme.bodyMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.autoProcessToggle),
            value: ref.watch(autoProcessSessionsProvider),
            onChanged: (v) => unawaited(ref.read(autoProcessSessionsProvider.notifier).set(v)),
          ),
        ],
      ),
    );
  }
}

class _SettingsList extends StatelessWidget {
  const _SettingsList();

  @override
  Widget build(BuildContext context) {
    final t = context.tr.nav;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          spookyIndex: 0,
          child: ListRow(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: t.account,
            subtitle: t.accountDescription,
            onTap: () => context.go('${AppPaths.settings}/account'),
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 1,
          child: Column(
            children: [
              ListRow(
                leading: const Icon(Icons.psychology_outlined),
                title: t.memory,
                subtitle: t.memoryDescription,
                onTap: () => context.go('${AppPaths.settings}/memory'),
              ),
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
        const _AutoProcessCard(),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 2,
          title: context.tr.theme.title,
          child: const Align(alignment: AlignmentDirectional.centerStart, child: ThemeSwitcher()),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 3,
          child: ListRow(
            leading: const Icon(Icons.logout),
            title: t.signOut,
            // The sign-out clean-up runs on the auth state change and the guard moves to the sign-in screen.
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
        ),
      ],
    );
  }
}
