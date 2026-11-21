// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../../../../features/tutor/voice/microphone_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(audioCapture)
final audioCaptureProvider = AudioCaptureProvider._();

final class AudioCaptureProvider
    extends $FunctionalProvider<AudioCapture, AudioCapture, AudioCapture>
    with $Provider<AudioCapture> {
  AudioCaptureProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioCaptureProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioCaptureHash();

  @$internal
  @override
  $ProviderElement<AudioCapture> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AudioCapture create(Ref ref) {
    return audioCapture(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AudioCapture value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AudioCapture>(value),
    );
  }
}

String _$audioCaptureHash() => r'f8139a056a823d48f4c922d7538783f57327fc8c';

/// One microphone for the session screen. The screen calls `open` and `close`; the app lifecycle releases the
/// recorder in the background by itself.

@ProviderFor(microphone)
final microphoneProvider = MicrophoneProvider._();

/// One microphone for the session screen. The screen calls `open` and `close`; the app lifecycle releases the
/// recorder in the background by itself.

final class MicrophoneProvider
    extends
        $FunctionalProvider<
          MicrophoneController,
          MicrophoneController,
          MicrophoneController
        >
    with $Provider<MicrophoneController> {
  /// One microphone for the session screen. The screen calls `open` and `close`; the app lifecycle releases the
  /// recorder in the background by itself.
  MicrophoneProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'microphoneProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$microphoneHash();

  @$internal
  @override
  $ProviderElement<MicrophoneController> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  MicrophoneController create(Ref ref) {
    return microphone(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MicrophoneController value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MicrophoneController>(value),
    );
  }
}

String _$microphoneHash() => r'f4b47d7c54763698a5170ee566b230abe3599d9c';
