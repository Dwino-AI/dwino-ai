import 'package:dwino_ai/core/ai/hybrid/hybrid_providers.dart';
import 'package:dwino_ai/core/ai/hybrid/hybrid_types.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_providers.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/search/text_embedder.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/features/models/model_setup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/models/fake_fetcher.dart';
import '../../helpers/fake_hybrid_bridge.dart';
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

  Future<MemoryModelFileStore> pumpSheet(WidgetTester tester, {int? free, List<ModelSpec>? specs}) async {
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
          modelPackSpecsProvider.overrideWithValue(specs ?? [spec]),
          hybridBridgeProvider.overrideWithValue(FakeHybridBridge(status: const HybridUnsupported())),
          meteredCheckProvider.overrideWithValue(() async => false),
          modelFileStoreProvider.overrideWith((ref) async => store),
          modelProvisionerProvider.overrideWith((ref) async => provisioner),
        ],
        child: testApp(const SingleChildScrollView(child: ModelSetupContent())),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('shows the size, downloads and then reports ready', (tester) async {
    await pumpSheet(tester);
    expect(find.byType(DownloadCard), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    // Ready is shown as "Voice is ready." or, once the compatibility check passed too, as "All set.".
    expect(
      find.text('Voice is ready.').evaluate().length +
          find.text('All set. Voice works on this device.').evaluate().length,
      1,
    );
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('not enough space shows the required amount and starts nothing', (tester) async {
    await pumpSheet(tester, free: 1024);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not enough free storage'), findsOneWidget);
    expect(find.text('Voice is ready.'), findsNothing);
  });
  testWidgets('optional files are listed unselected, and only a ticked one downloads with the required files', (
    tester,
  ) async {
    final optional = ModelSpec(
      id: kEmbeddingModelFileId,
      url: Uri.parse('https://x.test/e'),
      sha256: sha256Of(bytes),
      sizeBytes: bytes.length,
      required: false,
    );
    final store = await pumpSheet(tester, specs: [spec, optional]);
    expect(find.text('Optional downloads'), findsOneWidget);
    expect(find.text('Search by meaning'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(await store.hasFile('a.onnx'), isTrue);
    expect(await store.hasFile(kEmbeddingModelFileId), isFalse, reason: 'unticked options never download');

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(await store.hasFile(kEmbeddingModelFileId), isTrue);
  });
}
