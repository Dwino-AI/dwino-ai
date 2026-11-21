import 'package:dwino_ai/core/data/models/credit_models.dart';
import 'package:dwino_ai/core/data/models/enums.dart';
import 'package:dwino_ai/core/data/repositories/credit_request_repository.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:dwino_ai/core/utils/credit_format.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/features/credits/credit_request_policy.dart';
import 'package:dwino_ai/features/credits/credit_request_providers.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Joins status lines (kept out of string literals so the literal check stays meaningful).
const String kLineBreak = '\n';

String _locale() => LocaleSettings.currentLocale.languageTag;

/// A balance, rounded down.
String balanceText(int micro) => formatCredits(micro, locale: _locale());

/// A cost, rounded up (Requirement 10.12).
String costText(int micro) => formatCredits(micro, roundUp: true, locale: _locale());

String creditReasonLabel(Translations t, LedgerReason r) {
  final x = t.credits.reasons;
  return switch (r) {
    LedgerReason.grantRequest => x.grantRequest,
    LedgerReason.grantPurchase => x.grantPurchase,
    LedgerReason.grantTeacher => x.grantTeacher,
    LedgerReason.grantPromo => x.grantPromo,
    LedgerReason.grantAdjustment => x.grantAdjustment,
    LedgerReason.tutorTurn => x.tutorTurn,
    LedgerReason.transcription => x.transcription,
    LedgerReason.summary => x.summary,
    LedgerReason.tts => x.tts,
    LedgerReason.companionSummarize => x.companionSummarize,
    LedgerReason.companionTranslate => x.companionTranslate,
    LedgerReason.companionQuiz => x.companionQuiz,
    LedgerReason.companionGame => x.companionGame,
    LedgerReason.release => x.release,
    LedgerReason.expiryCharge => x.expiryCharge,
    LedgerReason.lateAdjustment => x.lateAdjustment,
    LedgerReason.unknown => x.unknown,
  };
}

/// Asks the user to confirm an estimated cost above the threshold (Requirement 13.3). Pass it to the AI gateway.
Future<bool> confirmCost(BuildContext context, int maxCostMicro) async {
  final t = context.tr.credits;
  return await AdaptiveSheet.show<bool>(
        context: context,
        title: t.confirmTitle,
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.confirmMessage(amount: costText(maxCostMicro))),
            const SizedBox(height: DwinoSpacing.xl),
            PrimaryButton(label: t.confirmAction, onPressed: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: DwinoSpacing.sm),
            TextAction(label: ctx.tr.common.cancel, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
        ),
      ) ??
      false;
}

/// Opens the credit request form for [workspaceId].
Future<void> showCreditRequestForm(BuildContext context, String workspaceId) => AdaptiveSheet.show<void>(
  context: context,
  title: context.tr.credits.request.title,
  builder: (_) => CreditRequestForm(workspaceId: workspaceId),
);

/// The form: purpose (1 to 500 characters) and an optional organization (up to 120), sent as the signed-in user.
class CreditRequestForm extends ConsumerStatefulWidget {
  final String workspaceId;
  const CreditRequestForm({super.key, required this.workspaceId});
  @override
  ConsumerState<CreditRequestForm> createState() => _CreditRequestFormState();
}

class _CreditRequestFormState extends ConsumerState<CreditRequestForm> {
  final _purpose = TextEditingController();
  final _organization = TextEditingController();
  String? _purposeError;
  String? _organizationError;
  bool _busy = false;

  @override
  void dispose() {
    _purpose.dispose();
    _organization.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = context.tr.credits.request;
    setState(() {
      _purposeError = CreditRequestPolicy.purposeError(_purpose.text) == null ? null : t.purposeInvalid;
      _organizationError = CreditRequestPolicy.organizationError(_organization.text) == null
          ? null
          : t.organizationInvalid;
    });
    if (_purposeError != null || _organizationError != null) return;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(creditRequestRepositoryProvider)
          .submit(
            workspaceId: widget.workspaceId,
            requesterId: uid,
            purpose: _purpose.text,
            organization: _organization.text.trim().isEmpty ? null : _organization.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      Toast.show(context, t.submitted, kind: StatusKind.success);
    } on CreditRequestRejected {
      if (mounted) Toast.show(context, t.failed, kind: StatusKind.danger);
    } catch (_) {
      if (mounted) Toast.show(context, t.failed, kind: StatusKind.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tr.credits.request;
    final inputs = ref.watch(creditRequestInputsProvider(widget.workspaceId));
    final canSubmit = inputs != null && CreditRequestPolicy.canSubmit(inputs);
    final entry = inputs == null ? null : CreditRequestPolicy.entry(inputs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.intro),
        const SizedBox(height: DwinoSpacing.lg),
        if (entry == CreditRequestEntry.offline) ...[const OfflineBanner(), const SizedBox(height: DwinoSpacing.md)],
        if (entry != null && entry != CreditRequestEntry.offline && !canSubmit) ...[
          CreditRequestStatusView(workspaceId: widget.workspaceId, showAction: false),
          const SizedBox(height: DwinoSpacing.md),
        ],
        TextField(
          controller: _purpose,
          enabled: !_busy,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: CreditRequest.maxPurposeLength,
          decoration: InputDecoration(labelText: t.purpose, helperText: t.purposeHelp, errorText: _purposeError),
        ),
        const SizedBox(height: DwinoSpacing.md),
        TextField(
          controller: _organization,
          enabled: !_busy,
          maxLength: CreditRequest.maxOrganizationLength,
          decoration: InputDecoration(labelText: t.organization, errorText: _organizationError),
        ),
        const SizedBox(height: DwinoSpacing.lg),
        PrimaryButton(label: t.submit, loading: _busy, onPressed: canSubmit && !_busy ? _submit : null),
        const SizedBox(height: DwinoSpacing.sm),
        TextAction(label: t.later, onPressed: _busy ? null : () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The status of the credit request and the action that fits it, wherever the form is offered (Requirement 53.7).
class CreditRequestStatusView extends ConsumerWidget {
  final String workspaceId;
  final bool showAction;
  const CreditRequestStatusView({super.key, required this.workspaceId, this.showAction = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inputs = ref.watch(creditRequestInputsProvider(workspaceId));
    if (inputs == null) return const SizedBox.shrink();
    final request = ref.watch(creditRequestProvider(workspaceId)).value;
    final t = context.tr.credits.request;
    final entry = CreditRequestPolicy.entry(inputs);
    void open() => showCreditRequestForm(context, workspaceId);
    final action = showAction ? open : null;
    return switch (entry) {
      CreditRequestEntry.hidden => const SizedBox.shrink(),
      CreditRequestEntry.available => StatusBanner(
        message: t.intro,
        actionLabel: showAction ? t.open : null,
        onAction: action,
      ),
      CreditRequestEntry.pending => StatusBanner(message: t.pending),
      CreditRequestEntry.approved => StatusBanner(
        kind: StatusKind.success,
        message: t.approved(amount: balanceText(request?.grantedMicro ?? 0)),
        actionLabel: showAction ? t.requestAgain : null,
        onAction: action,
      ),
      CreditRequestEntry.rejected => StatusBanner(
        kind: StatusKind.warning,
        message: [
          t.rejected,
          if ((request?.decisionNote ?? '').isNotEmpty) t.rejectedNote(note: request!.decisionNote!),
        ].join(kLineBreak),
        actionLabel: showAction ? t.requestAgain : null,
        onAction: action,
      ),
      CreditRequestEntry.blockedNeedsConsent => StatusBanner(kind: StatusKind.warning, message: t.needsConsent),
      CreditRequestEntry.unavailableFlag => StatusBanner(message: t.unavailable),
      CreditRequestEntry.offline => StatusBanner(kind: StatusKind.warning, message: t.offline),
    };
  }
}

/// Shown when a request was refused for lack of credits (Requirements 13.4, 53.3). The kept turn can be sent once
/// the balance allows it.
class InsufficientCreditsMessage extends ConsumerWidget {
  final String workspaceId;
  final String workspaceName;
  final int requiredMicro;
  final int availableMicro;
  final VoidCallback? onSend;
  const InsufficientCreditsMessage({
    super.key,
    required this.workspaceId,
    required this.workspaceName,
    required this.requiredMicro,
    required this.availableMicro,
    this.onSend,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tr.credits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusBanner(
          kind: StatusKind.warning,
          message: [
            t.insufficient(
              name: workspaceName,
              required: costText(requiredMicro),
              available: balanceText(availableMicro),
            ),
            t.insufficientKept,
          ].join(kLineBreak),
          actionLabel: onSend == null ? null : t.send,
          onAction: onSend,
        ),
        const SizedBox(height: DwinoSpacing.sm),
        CreditRequestStatusView(workspaceId: workspaceId),
      ],
    );
  }
}

/// The daily cap was reached; shows the reset time in the device time zone (Requirement 13.10).
class DailyCapMessage extends StatelessWidget {
  final DateTime resetAt;
  const DailyCapMessage({super.key, required this.resetAt});

  static String resetTime(DateTime resetAt, String locale) {
    final local = resetAt.toLocal();
    final now = DateTime.now();
    final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
    return (sameDay ? DateFormat.jm(locale) : DateFormat.MMMd(locale).add_jm()).format(local);
  }

  @override
  Widget build(BuildContext context) => StatusBanner(
    kind: StatusKind.warning,
    message: context.tr.credits.dailyCap(time: resetTime(resetAt, _locale())),
  );
}
