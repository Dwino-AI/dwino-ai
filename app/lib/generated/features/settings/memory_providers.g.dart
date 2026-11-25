// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/settings/memory_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The signed-in user's Student_Memory, listened to only while the memory settings are open.

@ProviderFor(studentMemory)
final studentMemoryProvider = StudentMemoryProvider._();

/// The signed-in user's Student_Memory, listened to only while the memory settings are open.

final class StudentMemoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<StudentMemory?>,
          StudentMemory?,
          Stream<StudentMemory?>
        >
    with $FutureModifier<StudentMemory?>, $StreamProvider<StudentMemory?> {
  /// The signed-in user's Student_Memory, listened to only while the memory settings are open.
  StudentMemoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'studentMemoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$studentMemoryHash();

  @$internal
  @override
  $StreamProviderElement<StudentMemory?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<StudentMemory?> create(Ref ref) {
    return studentMemory(ref);
  }
}

String _$studentMemoryHash() => r'c5ce49ec33860e5d21ed5f01b8bf4da64638f5cf';
