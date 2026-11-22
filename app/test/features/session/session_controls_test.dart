import 'package:dwino_ai/features/session/session_controls.dart';
import 'package:dwino_ai/features/session/session_upload_sheet.dart';
import 'package:dwino_ai/features/tutor/upload/upload_types.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  Widget cluster({
    bool muted = false,
    bool captionsOn = true,
    bool speaking = false,
    int uploads = 0,
    bool showMemory = true,
    void Function(SessionMenuAction)? onMenu,
    VoidCallback? onMute,
    VoidCallback? onStop,
  }) => testApp(
    Center(
      child: SessionControlCluster(
        muted: muted,
        captionsOn: captionsOn,
        speaking: speaking,
        uploadCount: uploads,
        canUndo: true,
        canRedo: false,
        showMemory: showMemory,
        onToggleMute: onMute ?? () {},
        onToggleCaptions: () {},
        onUpload: () {},
        onStop: onStop ?? () {},
        onMenu: onMenu ?? (_) {},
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

  testWidgets('stop shows only while the Tutor is speaking and calls back', (tester) async {
    var stopped = 0;
    await tester.pumpWidget(cluster());
    expect(find.byTooltip('Stop the tutor'), findsNothing);
    await tester.pumpWidget(cluster(speaking: true, onStop: () => stopped++));
    await tester.tap(find.byTooltip('Stop the tutor'));
    expect(stopped, 1);
  });

  testWidgets('the upload button shows the number of chosen files', (tester) async {
    await tester.pumpWidget(cluster(uploads: 3));
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('the overflow offers undo, memory and end, and reports the choice', (tester) async {
    SessionMenuAction? chosen;
    await tester.pumpWidget(cluster(onMenu: (a) => chosen = a));
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('What the tutor remembers'), findsOneWidget);
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();
    expect(chosen, SessionMenuAction.end);
  });

  testWidgets('the memory entry is left out of a Teacher_Workspace', (tester) async {
    await tester.pumpWidget(cluster(showMemory: false));
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('What the tutor remembers'), findsNothing);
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
