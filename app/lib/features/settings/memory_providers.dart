import 'package:dwino_ai/core/data/models/user_models.dart';
import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/state/user_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../generated/features/settings/memory_providers.g.dart';

/// The signed-in user's Student_Memory, listened to only while the memory settings are open.
@riverpod
Stream<StudentMemory?> studentMemory(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(memoryRepositoryProvider).watch(uid);
}
