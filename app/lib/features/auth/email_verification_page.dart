part of "login_page.dart";

class EmailVerificationPage extends StatefulWidget {
  final bool showHeader;
  final bool showSideWidget;
  final double? maxWidth;
  final String? redirectTo;

  /// Replaces `FirebaseAuth.instance`, for tests.
  final FirebaseAuth? auth;

  const EmailVerificationPage({
    super.key,
    this.showHeader = true,
    this.showSideWidget = true,
    this.maxWidth,
    this.redirectTo,
    this.auth,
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
            auth: widget.auth,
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
                  Toast.show(
                    context,
                    context.tr.auth.successBannerConfirming,
                    kind: StatusKind.success,
                    afterFrame: true,
                  );
                }
              }),
              AuthCancelledAction((_) {
                context.replace("/");
                Toast.show(context, context.tr.auth.errorBannerDisplayed, kind: StatusKind.danger, afterFrame: true);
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
