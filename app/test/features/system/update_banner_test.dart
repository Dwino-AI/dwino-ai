import 'package:dwino_ai/core/services/app_update/app_update_providers.dart';
import 'package:dwino_ai/features/system/update_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/pump_app.dart';

class _Update extends AppUpdate {
  final AppUpdateNotice initial;
  int reloads = 0;
  _Update(this.initial);

  @override
  AppUpdateNotice build() => initial;

  @override
  void reload() => reloads++;
}

void main() {
  setUpAll(loadAppFonts);

  Future<_Update> pump(WidgetTester tester, AppUpdateNotice notice) async {
    final fake = _Update(notice);
    await tester.pumpWidget(
      ProviderScope(overrides: [appUpdateProvider.overrideWith(() => fake)], child: testApp(const UpdateBanner())),
    );
    return fake;
  }

  testWidgets('nothing shows without a notice', (tester) async {
    await pump(tester, AppUpdateNotice.none);
    expect(find.textContaining('Dwino AI'), findsNothing);
  });

  testWidgets('the recommended update is a banner that can be dismissed', (tester) async {
    await pump(tester, AppUpdateNotice.recommended);
    expect(find.textContaining('newer version'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(find.textContaining('newer version'), findsNothing);
  });

  testWidgets('a newer web build offers a reload', (tester) async {
    final fake = await pump(tester, AppUpdateNotice.reload);
    expect(find.textContaining('Reload to use it'), findsOneWidget);
    await tester.tap(find.text('Reload'));
    expect(fake.reloads, 1);
  });
}
