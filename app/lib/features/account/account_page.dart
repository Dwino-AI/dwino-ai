import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/services/account_data_services.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/app_error.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/account/account_auth.dart';
import 'package:dwino_ai/features/account/account_providers.dart';
import 'package:dwino_ai/features/account/account_rules.dart';
import 'package:dwino_ai/features/account/deletion_progress.dart';
import 'package:dwino_ai/features/account/privacy_settings.dart';
import 'package:dwino_ai/features/auth/auth_error_categories.dart';
import 'package:dwino_ai/features/auth/auth_snapshot.dart';
import 'package:dwino_ai/features/onboarding/onboarding_logic.dart' show isPlausibleEmail;
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The account screen: sign-in methods, email, data export, memory and deletion. It uses Firebase Auth directly and
/// the design system; only the sign-in and verification screens use the prebuilt Firebase UI.
class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.account;
    final snapshot = ref.watch(authSnapshotProvider).value;
    final profile = ref.watch(currentProfileProvider).value?.valueOrNull;
    final available = ref.watch(availableSignInMethodsProvider);
    final linked = linkedMethods(snapshot?.providerIds ?? const []);
    final hasPassword = linked.contains(SignInMethod.password);
    final actions = _AccountActions(context, ref);
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SectionCard(
          spookyIndex: 0,
          child: Row(
            children: [
              Avatar(name: profile?.displayName ?? snapshot?.email ?? '', imageBytes: profile?.avatar, size: 56),
              const SizedBox(width: DwinoSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (profile != null) Text(profile.displayName, style: theme.textTheme.titleMedium),
                    if (snapshot?.email != null) Text(snapshot!.email!, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 1,
          title: t.signInMethods,
          padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.lg),
          child: Column(
            children: [
              for (final method in SignInMethod.values)
                if (linked.contains(method) || available.contains(method))
                  ListRow(
                    leading: Icon(_icon(method)),
                    title: _label(context.tr, method),
                    subtitle: linked.contains(method) ? t.linked : null,
                    trailing: linked.contains(method)
                        ? TextAction(label: t.unlink, onPressed: () => actions.unlink(method))
                        : TextAction(label: t.link, onPressed: () => actions.link(method)),
                  ),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 2,
          title: t.email,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(snapshot?.email ?? '', style: theme.textTheme.bodyLarge),
              const SizedBox(height: DwinoSpacing.md),
              if (hasPassword)
                SecondaryButton(label: t.changeEmail, icon: Icons.alternate_email, onPressed: actions.changeEmail)
              else
                Text(t.changeEmailProviderOnly, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 3,
          title: t.dataSection,
          padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.lg),
          child: Column(
            children: [
              ListRow(
                leading: const Icon(Icons.download_outlined),
                title: t.exportData,
                subtitle: t.exportDescription,
                onTap: actions.exportData,
              ),
              ListRow(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: t.privacyTitle,
                subtitle: t.privacyDescription,
                onTap: () => showPrivacySettings(context),
              ),
              ListRow(
                leading: const Icon(Icons.psychology_outlined),
                title: t.clearMemory,
                subtitle: t.clearMemoryDescription,
                onTap: actions.clearMemory,
              ),
            ],
          ),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        SectionCard(
          spookyIndex: 4,
          title: t.dangerSection,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.deleteDescription, style: theme.textTheme.bodyMedium),
              const SizedBox(height: DwinoSpacing.md),
              SecondaryButton(label: t.deleteAccount, icon: Icons.delete_outline, onPressed: actions.deleteAccount),
            ],
          ),
        ),
      ],
    );
  }
}

IconData _icon(SignInMethod m) => switch (m) {
  SignInMethod.password => Icons.mail_outline,
  SignInMethod.google => Icons.g_mobiledata,
  SignInMethod.apple => Icons.apple,
};

String _label(Translations t, SignInMethod m) => switch (m) {
  SignInMethod.password => t.account.methodPassword,
  SignInMethod.google => t.account.methodGoogle,
  SignInMethod.apple => t.account.methodApple,
};

/// The user actions of the screen. Each one reports its outcome with a toast and never throws.
class _AccountActions {
  final BuildContext context;
  final WidgetRef ref;
  _AccountActions(this.context, this.ref);

  Translations get _t => context.tr;
  String? get _uid => ref.read(currentUidProvider);

  Future<bool> _prompt() async =>
      await AdaptiveSheet.show<bool>(
        context: context,
        title: _t.account.reauthTitle,
        builder: (_) => ReauthSheet(methods: reauthMethods(ref)),
      ) ??
      false;

  /// A message for [error], or null when the user cancelled.
  String? _message(Object error) {
    if (error is AccountCancelledException) return null;
    if (error is LastSignInMethodException) return _t.account.lastMethod;
    if (error is FirebaseAuthException) {
      final category = categorizeAuthCode(error.code);
      if (category == AuthErrorCategory.cancelled) return null;
      if (category != AuthErrorCategory.other) return AuthError(category).message(_t);
    }
    return _t.account.operationFailed;
  }

  void _report(Object error) {
    final message = _message(error);
    if (message != null && context.mounted) Toast.show(context, message, kind: StatusKind.danger);
  }

  Future<void> link(SignInMethod method) async {
    final service = ref.read(accountServiceProvider);
    try {
      if (method == SignInMethod.password) {
        await AdaptiveSheet.show<void>(
          context: context,
          title: _t.account.setPasswordTitle,
          builder: (_) => InputSheet(
            fields: [
              InputField(
                label: _t.account.newPassword,
                obscure: true,
                validate: (v) =>
                    isAcceptablePassword(v) ? null : _t.account.passwordTooShort(count: kMinPasswordLength),
              ),
              InputField(label: _t.account.confirmPassword, obscure: true),
            ],
            actionLabel: _t.account.save,
            validateAll: (values) => values[0] == values[1] ? null : _t.account.passwordsDiffer,
            onSubmit: (values) => service.linkPassword(values[0], prompt: _prompt),
            describeError: _message,
          ),
        );
      } else {
        await service.linkProvider(method, prompt: _prompt);
      }
      if (context.mounted) Toast.show(context, _t.account.linkedSuccess, kind: StatusKind.success);
    } catch (e) {
      _report(e);
    }
  }

  Future<void> unlink(SignInMethod method) async {
    final service = ref.read(accountServiceProvider);
    if (!canUnlink(service.providerIds, method.providerId)) {
      Toast.show(context, _t.account.lastMethod, kind: StatusKind.warning);
      return;
    }
    final confirmed = await _confirm(_t.account.unlinkTitle, _t.account.unlinkMessage, _t.account.unlink);
    if (!confirmed) return;
    try {
      await service.unlink(method, prompt: _prompt);
      if (context.mounted) Toast.show(context, _t.account.unlinkedSuccess, kind: StatusKind.success);
    } catch (e) {
      _report(e);
    }
  }

  Future<void> changeEmail() async {
    final service = ref.read(accountServiceProvider);
    final sent = await AdaptiveSheet.show<bool>(
      context: context,
      title: _t.account.changeEmail,
      builder: (_) => InputSheet(
        description: _t.account.changeEmailHelp,
        fields: [
          InputField(
            label: _t.account.newEmail,
            keyboard: TextInputType.emailAddress,
            validate: (v) => isPlausibleEmail(v) ? null : _t.account.emailInvalid,
          ),
        ],
        actionLabel: _t.account.send,
        onSubmit: (values) => service.changeEmail(values[0], prompt: _prompt),
        describeError: _message,
      ),
    );
    if (sent == true && context.mounted) Toast.show(context, _t.account.changeEmailSent, kind: StatusKind.success);
  }

  Future<void> exportData() async {
    final uid = _uid;
    if (uid == null) return;
    var includeRecordings = false;
    final choice = await AdaptiveSheet.show<bool>(
      context: context,
      title: _t.account.exportData,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_t.account.exportDescription),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: includeRecordings,
              title: Text(_t.account.includeRecordings),
              onChanged: (v) => setState(() => includeRecordings = v ?? false),
            ),
            const SizedBox(height: DwinoSpacing.md),
            PrimaryButton(label: _t.account.exportData, onPressed: () => Navigator.of(ctx).pop(true)),
          ],
        ),
      ),
    );
    if (choice != true || !context.mounted) return;
    final service = ref.read(accountServiceProvider);
    Toast.show(context, _t.account.exportPreparing);
    try {
      // Export needs a recent sign-in (Requirement 2.6).
      final archive = await service.withRecentSignIn(
        prompt: _prompt,
        operation: () => ref.read(dataExportServiceProvider).build(uid: uid, includeRecordings: includeRecordings),
      );
      await ref.read(archiveSharerProvider).share(archive);
      if (context.mounted) Toast.show(context, _t.account.exportReady, kind: StatusKind.success);
    } catch (e) {
      if (e is AccountCancelledException) return;
      if (context.mounted) Toast.show(context, _t.account.exportFailed, kind: StatusKind.danger);
    }
  }

  Future<void> clearMemory() async {
    final uid = _uid;
    if (uid == null) return;
    if (!await _confirm(_t.account.clearMemoryTitle, _t.account.clearMemoryMessage, _t.account.clear)) return;
    try {
      await ref.read(memoryRepositoryProvider).clear(uid);
      if (context.mounted) Toast.show(context, _t.account.memoryCleared, kind: StatusKind.success);
    } catch (e) {
      _report(e);
    }
  }

  Future<void> deleteAccount() async {
    final uid = _uid;
    if (uid == null) return;
    if (!await _confirm(_t.account.deleteTitle, _t.account.deleteMessage, _t.account.deleteConfirm)) return;
    final service = ref.read(accountServiceProvider);
    try {
      // The deletion needs a recent sign-in; the Auth user is deleted last by the deletion service.
      await service.withRecentSignIn(prompt: _prompt, operation: () async {});
    } catch (e) {
      _report(e);
      return;
    }
    if (!context.mounted) return;
    final deletion = ref.read(accountDeletionServiceProvider);
    await AdaptiveSheet.show<void>(
      context: context,
      isDismissible: false,
      builder: (ctx) => DeletionProgressView(
        start: () => deletion.run(uid: uid),
        // Once the Auth user is gone the guard moves to the sign-in screen, so the sheet only has to close.
        onFinished: () => Navigator.of(ctx).maybePop(),
      ),
    );
  }

  Future<bool> _confirm(String title, String message, String action) async =>
      await AdaptiveSheet.show<bool>(
        context: context,
        title: title,
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message),
            const SizedBox(height: DwinoSpacing.xl),
            PrimaryButton(label: action, onPressed: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: DwinoSpacing.sm),
            TextAction(label: _t.common.cancel, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
        ),
      ) ??
      false;
}

/// One text field of an [InputSheet].
class InputField {
  final String label;
  final bool obscure;
  final TextInputType? keyboard;
  final String? Function(String value)? validate;
  const InputField({required this.label, this.obscure = false, this.keyboard, this.validate});
}

/// A small form in a sheet. It stays open while the action runs and when it fails, so the entered values survive a
/// re-authentication prompt or an error. It closes with `true` when [onSubmit] succeeds.
class InputSheet extends StatefulWidget {
  final String? description;
  final List<InputField> fields;
  final String actionLabel;
  final String? Function(List<String> values)? validateAll;
  final Future<void> Function(List<String> values) onSubmit;
  final String? Function(Object error) describeError;
  const InputSheet({
    super.key,
    this.description,
    required this.fields,
    required this.actionLabel,
    this.validateAll,
    required this.onSubmit,
    required this.describeError,
  });
  @override
  State<InputSheet> createState() => _InputSheetState();
}

class _InputSheetState extends State<InputSheet> {
  late final List<TextEditingController> _controllers = [for (final _ in widget.fields) TextEditingController()];
  final _errors = <int, String?>{};
  String? _formError;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final values = [for (final c in _controllers) c.text];
    final errors = <int, String?>{
      for (var i = 0; i < values.length; i++) i: widget.fields[i].validate?.call(values[i]),
    };
    final formError = errors.values.any((e) => e != null) ? null : widget.validateAll?.call(values);
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
      _formError = formError;
    });
    if (errors.values.any((e) => e != null) || formError != null) return;
    setState(() => _busy = true);
    try {
      await widget.onSubmit(values);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      // A cancelled re-authentication keeps the form as it is.
      if (mounted) setState(() => _formError = widget.describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.description != null) ...[Text(widget.description!), const SizedBox(height: DwinoSpacing.lg)],
        for (var i = 0; i < widget.fields.length; i++) ...[
          TextField(
            controller: _controllers[i],
            obscureText: widget.fields[i].obscure,
            keyboardType: widget.fields[i].keyboard,
            enabled: !_busy,
            autofocus: i == 0,
            decoration: InputDecoration(labelText: widget.fields[i].label, errorText: _errors[i]),
            onSubmitted: (_) => i == widget.fields.length - 1 ? _submit() : null,
          ),
          const SizedBox(height: DwinoSpacing.md),
        ],
        if (_formError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: DwinoSpacing.md),
            child: Semantics(
              liveRegion: true,
              child: Text(_formError!, style: TextStyle(color: context.colors.dangerText)),
            ),
          ),
        PrimaryButton(label: widget.actionLabel, loading: _busy, onPressed: _busy ? null : _submit),
      ],
    );
  }
}

/// Asks the user to sign in again with a method they have, then closes with `true`.
class ReauthSheet extends ConsumerStatefulWidget {
  final List<SignInMethod> methods;
  const ReauthSheet({super.key, required this.methods});
  @override
  ConsumerState<ReauthSheet> createState() => _ReauthSheetState();
}

class _ReauthSheetState extends ConsumerState<ReauthSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final cancelled =
          e is AccountCancelledException ||
          (e is FirebaseAuthException && categorizeAuthCode(e.code) == AuthErrorCategory.cancelled);
      setState(
        () => _error = cancelled
            ? null
            : e is FirebaseAuthException && categorizeAuthCode(e.code) != AuthErrorCategory.other
            ? AuthError(categorizeAuthCode(e.code)).message(context.tr)
            : context.tr.account.operationFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.account;
    final service = ref.read(accountServiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.reauthMessage),
        const SizedBox(height: DwinoSpacing.lg),
        if (widget.methods.contains(SignInMethod.password)) ...[
          TextField(
            controller: _password,
            obscureText: true,
            enabled: !_busy,
            autofocus: true,
            decoration: InputDecoration(labelText: t.reauthPassword),
            onSubmitted: (_) => _run(() => service.reauthenticateWithPassword(_password.text)),
          ),
          const SizedBox(height: DwinoSpacing.md),
          PrimaryButton(
            label: t.reauthWithPassword,
            loading: _busy,
            onPressed: _busy ? null : () => _run(() => service.reauthenticateWithPassword(_password.text)),
          ),
        ],
        for (final m in widget.methods.where((m) => m != SignInMethod.password)) ...[
          const SizedBox(height: DwinoSpacing.sm),
          SecondaryButton(
            label: m == SignInMethod.google ? t.reauthWithGoogle : t.reauthWithApple,
            icon: _icon(m),
            onPressed: _busy ? null : () => _run(() => service.reauthenticateWithProvider(m)),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: DwinoSpacing.md),
            child: Semantics(
              liveRegion: true,
              child: Text(_error!, style: TextStyle(color: context.colors.dangerText)),
            ),
          ),
        const SizedBox(height: DwinoSpacing.sm),
        TextAction(label: context.tr.common.cancel, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
      ],
    );
  }
}
