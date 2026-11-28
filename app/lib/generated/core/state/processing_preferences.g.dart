// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/state/processing_preferences.dart';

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
