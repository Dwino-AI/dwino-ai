part of "login_page.dart";

class EmailVerificationPage extends StatefulWidget {
  final bool showHeader;
  final bool showSideWidget;
  final double? maxWidth;
  final String? redirectTo;

  const EmailVerificationPage({
    super.key,
    this.showHeader = true,
    this.showSideWidget = true,
    this.maxWidth,
    this.redirectTo,
  });

  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  @override
  Widget build(BuildContext context) {
    return AuthThemProvider(
      child: Consumer(
        builder: (context, ref, _) {
          return EmailVerificationScreen(
            maxWidth: widget.maxWidth,
            headerBuilder: widget.showHeader
                ? (context, constraints, _) => _AuthHeaderWidget(constraints: constraints)
                : null,
            sideBuilder: widget.showSideWidget ? (context, constraints) => _AuthSideWidget() : null,
            actions: [
              EmailVerifiedAction(() async {
                await FirebaseAuth.instance.currentUser?.reload();
                await FirebaseAuth.instance.currentUser?.getIdToken(true);
                ref.invalidate(authSnapshotProvider);
                await _waitForFullStateUpdate(ref);
                if (context.mounted) {
                  context.replace(widget.redirectTo?.isNotEmpty == true ? widget.redirectTo! : "/");
                  showSuccessSnackBar(
                    context.tr.auth.successBannerConfirming,
                    context,
                    waitCurrentFrameToComplete: true,
                  );
                }
              }),
              AuthCancelledAction((_) {
                context.replace("/");
                showErrorSnackBar(
                  context.tr.auth.errorBannerDisplayed,
                  context,
                  waitCurrentFrameToComplete: true,
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Future<void> _waitForFullStateUpdate(WidgetRef ref) async {
    int attempts = 0;
    while (attempts++ < 60 && !(await ref.read(authSnapshotProvider.future)).isVerified) {
      await Future.delayed(Duration(milliseconds: 500 * (attempts / 10).ceil()));
    }
  }
}
