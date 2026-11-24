// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/routing/app_router.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(routeScreens)
final routeScreensProvider = RouteScreensProvider._();

final class RouteScreensProvider
    extends $FunctionalProvider<RouteScreens, RouteScreens, RouteScreens>
    with $Provider<RouteScreens> {
  RouteScreensProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'routeScreensProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$routeScreensHash();

  @$internal
  @override
  $ProviderElement<RouteScreens> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  RouteScreens create(Ref ref) {
    return routeScreens(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RouteScreens value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RouteScreens>(value),
    );
  }
}

String _$routeScreensHash() => r'4b41feb03a1581c71d6238fe34f8fd39b011d7a7';

/// Extra navigator observers (for example screen-view analytics).

@ProviderFor(routerObservers)
final routerObserversProvider = RouterObserversProvider._();

/// Extra navigator observers (for example screen-view analytics).

final class RouterObserversProvider
    extends
        $FunctionalProvider<
          List<NavigatorObserver>,
          List<NavigatorObserver>,
          List<NavigatorObserver>
        >
    with $Provider<List<NavigatorObserver>> {
  /// Extra navigator observers (for example screen-view analytics).
  RouterObserversProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'routerObserversProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$routerObserversHash();

  @$internal
  @override
  $ProviderElement<List<NavigatorObserver>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<NavigatorObserver> create(Ref ref) {
    return routerObservers(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<NavigatorObserver> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<NavigatorObserver>>(value),
    );
  }
}

String _$routerObserversHash() => r'68ed27042682eb36b9bd2c3d2c75c140a011c9b9';

/// One router for the app lifetime (Requirement 3).

@ProviderFor(appRouter)
final appRouterProvider = AppRouterProvider._();

/// One router for the app lifetime (Requirement 3).

final class AppRouterProvider
    extends $FunctionalProvider<GoRouter, GoRouter, GoRouter>
    with $Provider<GoRouter> {
  /// One router for the app lifetime (Requirement 3).
  AppRouterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appRouterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appRouterHash();

  @$internal
  @override
  $ProviderElement<GoRouter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GoRouter create(Ref ref) {
    return appRouter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GoRouter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GoRouter>(value),
    );
  }
}

String _$appRouterHash() => r'58c961251a849159465b4a978ea628cc87d79e59';
