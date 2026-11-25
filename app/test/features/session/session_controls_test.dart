import 'package:dwino_ai/features/session/session_controls.dart';
import 'package:dwino_ai/features/session/session_upload_sheet.dart';
import 'package:dwino_ai/features/tutor/upload/upload_types.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Widget cluster({bool muted = false, bool captionsOn = true, int uploads = 0, VoidCallback? onMute}) => testApp(
    Center(
      child: SessionControlCluster(
        muted: muted,
        captionsOn: captionsOn,
        uploadCount: uploads,
        onToggleMute: onMute ?? () {},
        onToggleCaptions: () {},
        onUpload: () {},
      ),
    ),
  );

  testWidgets('mute and captions controls are labelled for their next action', (tester) async {
    await tester.pumpWidget(cluster());
    expect(find.byTooltip('Turn the microphone off'), findsOneWidget);
    expect(find.byTooltip('Hide captions'), findsOneWidget);
    await tester.pumpWidget(cluster(muted: true, captionsOn: false));
    expect(find.byTooltip('Turn the microphone on'), findsOneWidget);
    expect(find.byTooltip('Show captions'), findsOneWidget);
  });

  testWidgets('the upload button shows the number of chosen files', (tester) async {
    await tester.pumpWidget(cluster(uploads: 3));
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('there is no overflow menu: undo and redo are on the tool bar, leaving is the back button', (
    tester,
  ) async {
    await tester.pumpWidget(cluster());
    expect(find.byTooltip('More'), findsNothing);
    expect(find.byType(PopupMenuButton<Object?>), findsNothing);
  });

  test('each upload problem has a plain-language message', () {
    final t = AppLocale.en.buildSync();
    for (final p in UploadProblem.values) {
      final m = uploadProblemMessage(t, UploadException(p, 'a.pdf'));
      expect(m, isNotEmpty);
    }
    expect(uploadProblemMessage(t, const UploadException(UploadProblem.unsupported, 'a.zip')), contains('a.zip'));
  });
}
