// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/session/processing/session_processing_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The automatic processing switch of Settings (Requirement 55.15). On by default.

@ProviderFor(AutoProcessSessions)
final autoProcessSessionsProvider = AutoProcessSessionsProvider._();

/// The automatic processing switch of Settings (Requirement 55.15). On by default.
final class AutoProcessSessionsProvider
    extends $NotifierProvider<AutoProcessSessions, bool> {
  /// The automatic processing switch of Settings (Requirement 55.15). On by default.
  AutoProcessSessionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'autoProcessSessionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$autoProcessSessionsHash();

  @$internal
  @override
  AutoProcessSessions create() => AutoProcessSessions();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$autoProcessSessionsHash() =>
    r'5ba2785729141511fbb6a69c7f2ca6ec0e5cb89a';

/// The automatic processing switch of Settings (Requirement 55.15). On by default.

abstract class _$AutoProcessSessions extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The processing jobs of this device. The state is what the status bar and the session list read.

@ProviderFor(SessionProcessing)
final sessionProcessingProvider = SessionProcessingProvider._();

/// The processing jobs of this device. The state is what the status bar and the session list read.
final class SessionProcessingProvider
    extends $NotifierProvider<SessionProcessing, ProcessingSnapshot> {
  /// The processing jobs of this device. The state is what the status bar and the session list read.
  SessionProcessingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sessionProcessingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sessionProcessingHash();

  @$internal
  @override
  SessionProcessing create() => SessionProcessing();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProcessingSnapshot value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProcessingSnapshot>(value),
    );
  }
}

String _$sessionProcessingHash() => r'77ed1175a6fa53fa06c2f47c62e40e8d59a71a2e';

/// The processing jobs of this device. The state is what the status bar and the session list read.

abstract class _$SessionProcessing extends $Notifier<ProcessingSnapshot> {
  ProcessingSnapshot build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ProcessingSnapshot, ProcessingSnapshot>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ProcessingSnapshot, ProcessingSnapshot>,
              ProcessingSnapshot,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
