import 'package:dwino_ai/core/design/theme.dart';
import 'package:dwino_ai/core/state/style_providers.dart';
import 'package:dwino_ai/core/widgets/ui_style_toast.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a failure to save the look shows a message about saving, not about changing', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TranslationProvider(
          child: MaterialApp(
            theme: lightTheme,
            home: Scaffold(body: UiStyleSaveFailureToast(child: const SizedBox())),
          ),
        ),
      ),
    );
    expect(find.byType(SnackBar), findsNothing);

    container.read(uiStyleSaveFailuresProvider.notifier).report();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final text = AppLocale.en.buildSync().uiStyle.saveFailed;
    expect(find.text(text), findsOneWidget);
    expect(text.toLowerCase(), contains("couldn't save"));
    expect(text.toLowerCase(), isNot(contains("couldn't change")));
    expect(text.toLowerCase(), isNot(contains("couldn't switch")));
  });
}
