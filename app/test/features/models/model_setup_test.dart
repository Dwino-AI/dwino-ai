import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/models/fake_fetcher.dart';
import '../../helpers/pump_app.dart';

class _Space implements FreeSpaceProbe {
  final int? free;
  _Space(this.free);
  @override
  Future<int?> freeBytes() async => free;
}

void main() {
  setUpAll(loadAppFonts);
  final bytes = bytesOf(2048);
  final spec = ModelSpec(
    id: 'a.onnx',
    url: Uri.parse('https://x.test/a'),
    sha256: sha256Of(bytes),
    sizeBytes: bytes.length,
  );

  Future<void> pumpSheet(WidgetTester tester, {int? free}) async {
    final store = MemoryModelFileStore();
    final provisioner = ModelProvisioner(
      store: store,
      fetcher: FakeFetcher(bytes, chunkSize: 512),
      space: _Space(free),
    );
    addTearDown(provisioner.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelPackSpecsProvider.overrideWithValue([spec]),
          meteredCheckProvider.overrideWithValue(() async => false),
          modelFileStoreProvider.overrideWith((ref) async => store),
          modelProvisionerProvider.overrideWith((ref) async => provisioner),
        ],
        child: testApp(const SingleChildScrollView(child: ModelSetupContent())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the size, downloads and then reports ready', (tester) async {
    await pumpSheet(tester);
    expect(find.byType(DownloadCard), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Voice is ready.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('not enough space shows the required amount and starts nothing', (tester) async {
    await pumpSheet(tester, free: 1024);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not enough free storage'), findsOneWidget);
    expect(find.text('Voice is ready.'), findsNothing);
  });
}
