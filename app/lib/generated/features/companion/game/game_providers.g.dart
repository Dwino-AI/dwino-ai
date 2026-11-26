// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/companion/game/game_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The score deltas of `thresholds.game`. Remote_Config always has a value (in-app defaults), so there is no loading
/// state; a game keeps the deltas it started with.

@ProviderFor(gameScores)
final gameScoresProvider = GameScoresProvider._();

/// The score deltas of `thresholds.game`. Remote_Config always has a value (in-app defaults), so there is no loading
/// state; a game keeps the deltas it started with.

final class GameScoresProvider
    extends $FunctionalProvider<GameScores, GameScores, GameScores>
    with $Provider<GameScores> {
  /// The score deltas of `thresholds.game`. Remote_Config always has a value (in-app defaults), so there is no loading
  /// state; a game keeps the deltas it started with.
  GameScoresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gameScoresProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gameScoresHash();

  @$internal
  @override
  $ProviderElement<GameScores> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GameScores create(Ref ref) {
    return gameScores(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GameScores value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GameScores>(value),
    );
  }
}

String _$gameScoresHash() => r'7ce008240e376c4c728400b5eb238afba076b885';

@ProviderFor(gameDraw)
final gameDrawProvider = GameDrawProvider._();

final class GameDrawProvider
    extends $FunctionalProvider<GameDraw, GameDraw, GameDraw>
    with $Provider<GameDraw> {
  GameDrawProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'gameDrawProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$gameDrawHash();

  @$internal
  @override
  $ProviderElement<GameDraw> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GameDraw create(Ref ref) {
    return gameDraw(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GameDraw value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GameDraw>(value),
    );
  }
}

String _$gameDrawHash() => r'd14ba653de8cfc22d3fdb10e0a3f41db4fe0debe';
