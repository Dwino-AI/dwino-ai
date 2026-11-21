import 'package:dwino_ai/core/models/model_store.dart';

Future<ModelFileStore> createPlatformModelStore() async => MemoryModelFileStore();

FreeSpaceProbe createFreeSpaceProbe() => const _UnknownSpace();

class _UnknownSpace implements FreeSpaceProbe {
  const _UnknownSpace();
  @override
  Future<int?> freeBytes() async => null;
}
