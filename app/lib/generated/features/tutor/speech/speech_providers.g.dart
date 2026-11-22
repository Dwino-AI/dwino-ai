// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/tutor/speech/speech_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Opens Phonon from the model store, or from the package's own copy when the store keeps files in memory (web).
/// Throws when the voice pack is not installed: nothing is downloaded here, only an explicit user action does that.

@ProviderFor(localTtsOpener)
final localTtsOpenerProvider = LocalTtsOpenerProvider._();

/// Opens Phonon from the model store, or from the package's own copy when the store keeps files in memory (web).
/// Throws when the voice pack is not installed: nothing is downloaded here, only an explicit user action does that.

final class LocalTtsOpenerProvider
    extends
        $FunctionalProvider<
          Future<TextToSpeech> Function(),
          Future<TextToSpeech> Function(),
          Future<TextToSpeech> Function()
        >
    with $Provider<Future<TextToSpeech> Function()> {
  /// Opens Phonon from the model store, or from the package's own copy when the store keeps files in memory (web).
  /// Throws when the voice pack is not installed: nothing is downloaded here, only an explicit user action does that.
  LocalTtsOpenerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localTtsOpenerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localTtsOpenerHash();

  @$internal
  @override
  $ProviderElement<Future<TextToSpeech> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<TextToSpeech> Function() create(Ref ref) {
    return localTtsOpener(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<TextToSpeech> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<TextToSpeech> Function()>(
        value,
      ),
    );
  }
}

String _$localTtsOpenerHash() => r'bdf3495a17d62ac7b1d75a679a29ae191d7a42e2';

/// The Local_TTS Self_Test. Without the voice pack the case throws, which leaves Local_TTS unverified and uncached;
/// it runs again once the pack is installed.

@ProviderFor(speechSelfTests)
final speechSelfTestsProvider = SpeechSelfTestsProvider._();

/// The Local_TTS Self_Test. Without the voice pack the case throws, which leaves Local_TTS unverified and uncached;
/// it runs again once the pack is installed.

final class SpeechSelfTestsProvider
    extends
        $FunctionalProvider<
          List<SelfTestCase>,
          List<SelfTestCase>,
          List<SelfTestCase>
        >
    with $Provider<List<SelfTestCase>> {
  /// The Local_TTS Self_Test. Without the voice pack the case throws, which leaves Local_TTS unverified and uncached;
  /// it runs again once the pack is installed.
  SpeechSelfTestsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'speechSelfTestsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$speechSelfTestsHash();

  @$internal
  @override
  $ProviderElement<List<SelfTestCase>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<SelfTestCase> create(Ref ref) {
    return speechSelfTests(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<SelfTestCase> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<SelfTestCase>>(value),
    );
  }
}

String _$speechSelfTestsHash() => r'a3132f7e9ecf0000e24f116f1177657d2defdb28';
