// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../core/search/embedder_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The embedder, opened from the model store on first use. Throws when the embedding model is not installed:
/// nothing is downloaded here, only an explicit user action does that.

@ProviderFor(textEmbedderHolder)
final textEmbedderHolderProvider = TextEmbedderHolderProvider._();

/// The embedder, opened from the model store on first use. Throws when the embedding model is not installed:
/// nothing is downloaded here, only an explicit user action does that.

final class TextEmbedderHolderProvider
    extends $FunctionalProvider<EmbedderHolder, EmbedderHolder, EmbedderHolder>
    with $Provider<EmbedderHolder> {
  /// The embedder, opened from the model store on first use. Throws when the embedding model is not installed:
  /// nothing is downloaded here, only an explicit user action does that.
  TextEmbedderHolderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'textEmbedderHolderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$textEmbedderHolderHash();

  @$internal
  @override
  $ProviderElement<EmbedderHolder> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  EmbedderHolder create(Ref ref) {
    return textEmbedderHolder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmbedderHolder value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmbedderHolder>(value),
    );
  }
}

String _$textEmbedderHolderHash() =>
    r'c5cb4c1d94e48b3f6ffa281c14d8831f6e3c8ace';

/// The version of the vectors the installed manifest entry makes, or null when Remote_Config lists no embedding model.

@ProviderFor(embeddingVersion)
final embeddingVersionProvider = EmbeddingVersionProvider._();

/// The version of the vectors the installed manifest entry makes, or null when Remote_Config lists no embedding model.

final class EmbeddingVersionProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The version of the vectors the installed manifest entry makes, or null when Remote_Config lists no embedding model.
  EmbeddingVersionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'embeddingVersionProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$embeddingVersionHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return embeddingVersion(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$embeddingVersionHash() => r'dcef620e39846ecf42da876f4d1007947e53562e';

/// The embedder Self_Test. Without the model the case throws, which leaves semantic search unverified and uncached;
/// it runs again once the model is installed.

@ProviderFor(searchSelfTests)
final searchSelfTestsProvider = SearchSelfTestsProvider._();

/// The embedder Self_Test. Without the model the case throws, which leaves semantic search unverified and uncached;
/// it runs again once the model is installed.

final class SearchSelfTestsProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  /// The embedder Self_Test. Without the model the case throws, which leaves semantic search unverified and uncached;
  /// it runs again once the model is installed.
  SearchSelfTestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchSelfTestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchSelfTestsHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return searchSelfTests(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$searchSelfTestsHash() => r'1905a7a14cf6051f22b32d813910bb55f0bccc87';
