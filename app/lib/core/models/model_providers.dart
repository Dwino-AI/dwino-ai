import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dwino_ai/core/models/http_range_fetcher.dart';
import 'package:dwino_ai/core/models/model_downloader.dart';
import 'package:dwino_ai/core/models/model_manifest.dart';
import 'package:dwino_ai/core/models/model_provisioner.dart';
import 'package:dwino_ai/core/models/model_store.dart';
import 'package:dwino_ai/core/models/model_store_factory.dart';
import 'package:dwino_ai/core/remote_config/remote_settings_providers.dart';
import 'package:dwino_ai/core/services/networking/http_client/http_client.dart';
import 'package:dwino_ai/core/services/telemetry_consent.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/core/models/model_providers.g.dart';

/// The platform file store. Opened lazily, after the first frame, when something first needs the Model_Pack.
@Riverpod(keepAlive: true)
Future<ModelFileStore> modelFileStore(Ref ref) => createPlatformModelStore();

/// False when files vanish with the page (web without OPFS).
@riverpod
Future<bool> modelStorePersistent(Ref ref) async => (await ref.watch(modelFileStoreProvider.future)).persistent;

/// The files of the Model_Pack that Remote_Config lists now, with build-time URL overrides applied.
@riverpod
List<ModelSpec> modelPackSpecs(Ref ref) =>
    modelSpecs(ref.watch(appSectionProvider.select((a) => a.modelPack)));

@Riverpod(keepAlive: true)
Future<ModelProvisioner> modelProvisioner(Ref ref) async {
  final provisioner = ModelProvisioner(
    store: await ref.watch(modelFileStoreProvider.future),
    fetcher: HttpRangeFetcher(TexaHttpClient.create()),
    space: createFreeSpaceProbe(),
    onEvent: ref.read(analyticsServiceProvider).log,
  );
  ref.onDispose(provisioner.dispose);
  return provisioner;
}

/// Whether the device is on mobile data only. The web has no metered signal (Requirement 30.9). Tests override it.
@Riverpod(keepAlive: true)
Future<bool> Function() meteredCheck(Ref ref) => () async {
  if (kIsWeb) return false;
  final result = await Connectivity().checkConnectivity();
  return result.contains(ConnectivityResult.mobile) && !result.contains(ConnectivityResult.wifi);
};

/// State of the files for the setup UI and for features that wait for the Model_Pack.
@Riverpod(keepAlive: true)
class ModelPackState extends _$ModelPackState {
  @override
  Map<String, FileState> build() {
    unawaited(_init());
    return const {};
  }

  Future<void> _init() async {
    final provisioner = await ref.read(modelProvisionerProvider.future);
    final subscription = provisioner.changes.listen((s) => state = s);
    ref.onDispose(subscription.cancel);
    await refresh();
  }

  Future<void> refresh() async {
    final provisioner = await ref.read(modelProvisionerProvider.future);
    await provisioner.refresh(ref.read(modelPackSpecsProvider));
    state = provisioner.states;
  }

  /// Starts the download of the files still missing. [files] limits it to some ids (for example only the required
  /// files). Returns what stopped it, if anything.
  Future<Preflight> start({bool confirmedMetered = false, bool Function(ModelSpec)? where}) async {
    final provisioner = await ref.read(modelProvisionerProvider.future);
    final specs = [
      for (final s in ref.read(modelPackSpecsProvider))
        if (where?.call(s) ?? true) s,
    ];
    return provisioner.start(
      specs,
      onMeteredConnection: await ref.read(meteredCheckProvider)(),
      confirmedMetered: confirmedMetered,
    );
  }

  Future<void> cancel() async => (await ref.read(modelProvisionerProvider.future)).cancel();

  Future<void> remove(ModelSpec spec) async => (await ref.read(modelProvisionerProvider.future)).remove(spec);
}

/// True when every required file of the pack is stored and verified.
@riverpod
bool modelPackReady(Ref ref) {
  final states = ref.watch(modelPackStateProvider);
  final specs = ref.watch(modelPackSpecsProvider);
  return specs.where((s) => s.required).every((s) => states[s.id]?.status == FileStatus.ready);
}
