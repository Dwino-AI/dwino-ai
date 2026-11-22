// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../features/session/session_open_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SessionOpen)
final sessionOpenProvider = SessionOpenFamily._();

final class SessionOpenProvider
    extends $NotifierProvider<SessionOpen, SessionOpenState> {
  SessionOpenProvider._({
    required SessionOpenFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'sessionOpenProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$sessionOpenHash();

  @override
  String toString() {
    return r'sessionOpenProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  SessionOpen create() => SessionOpen();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SessionOpenState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SessionOpenState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SessionOpenProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$sessionOpenHash() => r'4af186c2224e505bd9b9a713a66c91b7c411ae9e';

final class SessionOpenFamily extends $Family
    with
        $ClassFamilyOverride<
          SessionOpen,
          SessionOpenState,
          SessionOpenState,
          SessionOpenState,
          (String, String)
        > {
  SessionOpenFamily._()
    : super(
        retry: null,
        name: r'sessionOpenProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  SessionOpenProvider call(String workspaceId, String sessionId) =>
      SessionOpenProvider._(argument: (workspaceId, sessionId), from: this);

  @override
  String toString() => r'sessionOpenProvider';
}

abstract class _$SessionOpen extends $Notifier<SessionOpenState> {
  late final _$args = ref.$arg as (String, String);
  String get workspaceId => _$args.$1;
  String get sessionId => _$args.$2;

  SessionOpenState build(String workspaceId, String sessionId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SessionOpenState, SessionOpenState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SessionOpenState, SessionOpenState>,
              SessionOpenState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
