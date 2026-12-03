import 'package:dwino_ai/core/age/age.dart';
import 'package:dwino_ai/core/age/age_providers.dart';
import 'package:dwino_ai/core/constants.dart'
    show dwinoPrivacyPolicyUrl, dwinoTermsOfServiceUrl;
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/design/spooky/spooky_motion.dart'
    show spookyStill;
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/utils/app_log.dart';
import 'package:dwino_ai/core/widgets/standard_only_scope.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/onboarding/onboarding_controller.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

/// Four steps: who you are, how the tutor runs, consent, the look of the app. A user who only has to accept a newer
/// terms or privacy version sees the consent step alone.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  OnboardingStep? _step;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).value?.valueOrNull;
    final draft = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);
    final consent = ref.watch(consentConfigProvider);
    final reacceptOnly = profile?.onboardingComplete == true;
    final step = reacceptOnly
        ? OnboardingStep.consent
        : (_step ?? draft.firstIncomplete);
    final now = ref.watch(ageClockProvider)();
    final storedPair =
        profile?.birthYear != null && profile?.birthMonth != null;
    final birthYear = storedPair ? profile!.birthYear : draft.birthYear;
    final birthMonth = storedPair ? profile!.birthMonth : draft.birthMonth;
    final band = birthYear == null || birthMonth == null
        ? null
        : ageBand(
            birthYear: birthYear,
            birthMonth: birthMonth,
            now: now,
            config: consent,
          );
    final t = context.tr.onboarding;

    if (!reacceptOnly &&
        step != OnboardingStep.profile &&
        band == AgeBand.belowMinimum) {
      return _TooYoung(minimumAge: consent.minimumAge);
    }

    final Widget body = switch (step) {
      OnboardingStep.profile => _ProfileStep(
        draft: draft,
        controller: controller,
        years: selectableBirthYears(now.year, consent),
      ),
      OnboardingStep.preferences => _PreferencesStep(
        draft: draft,
        controller: controller,
      ),
      OnboardingStep.consent => _ConsentStep(
        draft: draft,
        controller: controller,
        minor: band == AgeBand.minor,
        consentAge: consent.consentAge,
        reacceptOnly: reacceptOnly,
      ),
      OnboardingStep.theme => const _ThemeStep(),
    };

    final canContinue = switch (step) {
      OnboardingStep.profile => draft.profileDone,
      OnboardingStep.preferences => true,
      OnboardingStep.consent =>
        draft.legalAccepted &&
            (reacceptOnly || draft.telemetryDecided) &&
            (band != AgeBand.minor ||
                !draft.guardianConfirmed ||
                draft.guardianComplete),
      OnboardingStep.theme => true,
    };

    Future<void> next() async {
      switch (step) {
        case OnboardingStep.profile:
          setState(() => _step = OnboardingStep.preferences);
        case OnboardingStep.preferences:
          controller.update((d) => d.copyWith(preferencesDone: true));
          setState(() => _step = OnboardingStep.consent);
        case OnboardingStep.consent when !reacceptOnly:
          setState(() => _step = OnboardingStep.theme);
        case OnboardingStep.consent || OnboardingStep.theme:
          setState(() => _saving = true);
          try {
            await controller.complete();
            if (context.mounted) context.go('/');
          } catch (e) {
            AppLog.error(LogCode.unhandled, error: e);
            if (context.mounted) {
              Toast.show(context, t.saveFailed, kind: StatusKind.danger);
            }
          } finally {
            if (mounted) setState(() => _saving = false);
          }
      }
    }

    final index = reacceptOnly ? 0 : step.index;
    final total = reacceptOnly ? 1 : OnboardingStep.values.length;
    // The step that finishes onboarding: the look step, or the consent step alone when only a new version is accepted.
    final last = step == OnboardingStep.theme || reacceptOnly;
    final page = Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DwinoSpacing.xl),
          child: ContentFrame(
            maxWidth: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (total > 1) ...[
                  Semantics(
                    label: t.progress(current: index + 1, total: total),
                    child: LinearProgressIndicator(value: (index + 1) / total),
                  ),
                  const SizedBox(height: DwinoSpacing.sm),
                  Text(
                    t.progress(current: index + 1, total: total),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: DwinoSpacing.xl),
                ],
                body,
                const SizedBox(height: DwinoSpacing.xl),
                Row(
                  children: [
                    // The last step has no way back to the earlier steps (Requirement 9.17).
                    if (index > 0 && !last)
                      TextAction(
                        label: t.back,
                        onPressed: _saving
                            ? null
                            : () => setState(
                                () => _step = OnboardingStep.values[index - 1],
                              ),
                      ),
                    const Spacer(),
                    PrimaryButton(
                      label: last ? t.finish : t.next,
                      loading: _saving,
                      onPressed: canContinue && !_saving ? next : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Steps 1 to 3 are Standard-only screens. The last step follows the app-wide look and keeps the user on it when
    // the platform or browser back action is used (Requirement 9.18).
    return last
        ? PopScope(canPop: false, child: page)
        : StandardOnlyScope(child: page);
  }
}

class _ProfileStep extends StatelessWidget {
  final OnboardingDraft draft;
  final OnboardingController controller;
  final List<int> years;
  const _ProfileStep({
    required this.draft,
    required this.controller,
    required this.years,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tr.onboarding;
    final name = sanitizeDisplayName(draft.displayName);
    final months = DateFormat.MMMM(LocaleSettings.currentLocale.languageTag);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.profileTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DwinoSpacing.xl),
        TextFormField(
          initialValue: draft.displayName,
          maxLength: kDisplayNameMaxLength,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          decoration: InputDecoration(
            labelText: t.displayName,
            helperText: t.displayNameHelp,
            errorText: draft.displayName.isNotEmpty && !isValidDisplayName(name)
                ? t.displayNameInvalid
                : null,
          ),
          onChanged: (v) => controller.update(
            (d) => d.copyWith(displayName: sanitizeDisplayName(v)),
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: draft.birthMonth,
                isExpanded: true,
                decoration: InputDecoration(labelText: t.birthMonth),
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(
                      value: m,
                      child: Text(months.format(DateTime.utc(2000, m))),
                    ),
                ],
                onChanged: (m) =>
                    controller.update((d) => d.copyWith(birthMonth: m)),
              ),
            ),
            const SizedBox(width: DwinoSpacing.md),
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: draft.birthYear,
                isExpanded: true,
                decoration: InputDecoration(labelText: t.birthYear),
                items: [
                  for (final y in years)
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: (y) =>
                    controller.update((d) => d.copyWith(birthYear: y)),
              ),
            ),
          ],
        ),
        const SizedBox(height: DwinoSpacing.sm),
        Text(t.birthDateHelp, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _PreferencesStep extends StatelessWidget {
  final OnboardingDraft draft;
  final OnboardingController controller;
  const _PreferencesStep({required this.draft, required this.controller});

  @override
  Widget build(BuildContext context) {
    final t = context.tr.onboarding;
    final pref = draft.inferencePreference;
    final current = draft.locale ?? LocaleSettings.currentLocale.languageTag;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            t.preferencesTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DwinoSpacing.xl),
        OptionCard(
          icon: Icons.cloud_outlined,
          title: t.cloudOnlyTitle,
          description: t.cloudOnlyDescription,
          selected: pref == InferencePreference.cloudOnly,
          onTap: () => controller.update(
            (d) =>
                d.copyWith(inferencePreference: InferencePreference.cloudOnly),
          ),
        ),
        const SizedBox(height: DwinoSpacing.md),
        OptionCard(
          icon: Icons.phone_android_outlined,
          title: t.onDeviceTitle,
          description: t.onDeviceDescription,
          selected: pref == InferencePreference.onDeviceWithCloudFallback,
          onTap: () => controller.update(
            (d) => d.copyWith(
              inferencePreference:
                  InferencePreference.onDeviceWithCloudFallback,
            ),
          ),
        ),
        const SizedBox(height: DwinoSpacing.xl),
        DropdownButtonFormField<String>(
          initialValue: current,
          decoration: InputDecoration(labelText: t.language),
          items: [
            for (final l in AppLocale.values)
              DropdownMenuItem(
                value: l.languageTag,
                child: Text(l.buildSync().common.languageName),
              ),
          ],
          onChanged: (tag) {
            if (tag == null) return;
            LocaleSettings.setLocaleRaw(tag);
            controller.update((d) => d.copyWith(locale: tag));
          },
        ),
      ],
    );
  }
}

class _ConsentStep extends ConsumerWidget {
  final OnboardingDraft draft;
  final OnboardingController controller;
  final bool minor;
  final int consentAge;
  final bool reacceptOnly;
  const _ConsentStep({
    required this.draft,
    required this.controller,
    required this.minor,
    required this.consentAge,
    required this.reacceptOnly,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.onboarding;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            reacceptOnly ? t.newVersionTitle : t.consentTitle,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        if (reacceptOnly) ...[
          const SizedBox(height: DwinoSpacing.sm),
          Text(t.newVersionMessage),
        ],
        const SizedBox(height: DwinoSpacing.lg),
        Wrap(
          spacing: DwinoSpacing.sm,
          children: [
            TextAction(
              label: t.readTerms,
              onPressed: () => launchUrl(Uri.parse(dwinoTermsOfServiceUrl)),
            ),
            TextAction(
              label: t.readPrivacy,
              onPressed: () => launchUrl(Uri.parse(dwinoPrivacyPolicyUrl)),
            ),
          ],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: draft.legalAccepted,
          title: Text(t.acceptLegal),
          onChanged: (v) =>
              controller.update((d) => d.copyWith(legalAccepted: v ?? false)),
        ),
        if (!reacceptOnly) ...[
          const SizedBox(height: DwinoSpacing.lg),
          SectionCard(
            title: t.analyticsTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.analyticsDescription),
                const SizedBox(height: DwinoSpacing.lg),
                // Two separate choices: usage statistics and crash reports (Requirement 36.6).
                Text(
                  t.usageDataTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  t.usageDataDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: DwinoSpacing.sm),
                SegmentedChoice<bool?>(
                  value: draft.analytics,
                  options: [
                    ChoiceOption(value: true, label: t.analyticsYes),
                    ChoiceOption(value: false, label: t.analyticsNo),
                  ],
                  onChanged: (v) =>
                      controller.update((d) => d.copyWith(analytics: v)),
                ),
                const SizedBox(height: DwinoSpacing.lg),
                Text(
                  t.crashReportsTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  t.crashReportsDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: DwinoSpacing.sm),
                SegmentedChoice<bool?>(
                  value: draft.crashReports,
                  options: [
                    ChoiceOption(value: true, label: t.analyticsYes),
                    ChoiceOption(value: false, label: t.analyticsNo),
                  ],
                  onChanged: (v) =>
                      controller.update((d) => d.copyWith(crashReports: v)),
                ),
              ],
            ),
          ),
        ],
        if (minor && !reacceptOnly) ...[
          const SizedBox(height: DwinoSpacing.lg),
          SectionCard(
            title: t.parentalTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.parentalDescription(age: consentAge)),
                const SizedBox(height: DwinoSpacing.md),
                TextFormField(
                  initialValue: draft.guardianName,
                  maxLength: kDisplayNameMaxLength,
                  decoration: InputDecoration(labelText: t.guardianName),
                  onChanged: (v) => controller.update(
                    (d) => d.copyWith(guardianName: sanitizeDisplayName(v)),
                  ),
                ),
                TextFormField(
                  initialValue: draft.guardianEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: t.guardianEmail,
                    errorText:
                        draft.guardianEmail.isNotEmpty &&
                            !isPlausibleEmail(draft.guardianEmail)
                        ? t.guardianEmailInvalid
                        : null,
                  ),
                  onChanged: (v) =>
                      controller.update((d) => d.copyWith(guardianEmail: v)),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: draft.guardianConfirmed,
                  title: Text(t.guardianConfirm),
                  onChanged: (v) => controller.update(
                    (d) => d.copyWith(guardianConfirmed: v ?? false),
                  ),
                ),
                if (!draft.guardianConfirmed)
                  Text(t.parentalLater, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The look of the app. It applies at once, so the choice can be judged on the screen it is made on. The pending look
/// is written to the profile when onboarding completes.
class _ThemeStep extends ConsumerWidget {
  const _ThemeStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final style = ref.watch(uiStyleChoiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.tr.uiStyle.title,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DwinoSpacing.md),
        OptionCard(
          icon: Symbols.palette,
          title: context.tr.uiStyle.standard,
          description: context.tr.uiStyle.standardDescription,
          selected: style == UiStyle.standard,
          onTap: () =>
              ref.read(uiStyleChoiceProvider.notifier).set(UiStyle.standard),
        ),
        const SizedBox(height: DwinoSpacing.md),
        OptionCard(
          icon: Symbols.skull,
          title: context.tr.uiStyle.spooky,
          description: context.tr.uiStyle.spookyDescription,
          selected: style == UiStyle.spooky,
          onTap: () =>
              ref.read(uiStyleChoiceProvider.notifier).set(UiStyle.spooky),
        ),
        if (spookyStill(context)) ...[
          const SizedBox(height: DwinoSpacing.md),
          Text(
            context.tr.uiStyle.reducedMotionNote,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _TooYoung extends StatefulWidget {
  final int minimumAge;
  const _TooYoung({required this.minimumAge});

  @override
  State<_TooYoung> createState() => _TooYoungState();
}

class _TooYoungState extends State<_TooYoung> {
  bool _busy = false;

  /// No account is kept below the Minimum_Age (Requirement 5.3): the just-created sign-in is deleted. When Firebase
  /// asks for a recent sign-in first, the user is signed out instead.
  Future<void> _leave() async {
    setState(() => _busy = true);
    final auth = FirebaseAuth.instance;
    try {
      await auth.currentUser?.delete();
    } catch (_) {
      await auth.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.onboarding;
    return StandardOnlyScope(
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ContentFrame(
              maxWidth: 560,
              padding: const EdgeInsets.all(DwinoSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmptyState(
                    icon: Icons.lock_outline,
                    message: t.tooYoungMessage(age: widget.minimumAge),
                  ),
                  const SizedBox(height: DwinoSpacing.lg),
                  SecondaryButton(
                    label: t.tooYoungAction,
                    loading: _busy,
                    onPressed: _busy ? null : _leave,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
