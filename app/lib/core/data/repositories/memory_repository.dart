import 'package:dwino_ai/core/data/models/user_models.dart';

abstract interface class MemoryRepository {
  Future<StudentMemory?> get(String uid);

  Stream<StudentMemory?> watch(String uid);

  /// Stores [text] (at most 2 000 characters).
  Future<void> save(String uid, String text);

  /// Removes the stored text; later requests get no memory.
  Future<void> clear(String uid);
}
