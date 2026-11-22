// Web encoder: WebCodecs H.264 video and Opus audio, muxed to MP4 by the vendored mp4-muxer (Requirement 23.2).
// Every VideoFrame and AudioData is closed right after it is submitted.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:dwino_ai/features/tutor/capture/encoder/vendor/mp4_muxer_source.dart' deferred as vendor;
import 'package:web/web.dart' as web;

TurnVideoEncoder createPlatformEncoder() => WebTurnVideoEncoder();

/// Web encodes stay in memory; there are no temporary files to clean.
Future<void> cleanTurnEncodingFiles() async {}

// --- Minimal WebCodecs and mp4-muxer bindings ---------------------------------------------------------

@JS('VideoEncoder')
extension type _VideoEncoder._(JSObject _) implements JSObject {
  external factory _VideoEncoder(JSObject init);
  external void configure(JSObject config);
  external void encode(_VideoFrame frame, JSObject options);
  external JSPromise<JSAny?> flush();
  external void close();
  external String get state;
}

@JS('AudioEncoder')
extension type _AudioEncoder._(JSObject _) implements JSObject {
  external factory _AudioEncoder(JSObject init);
  external void configure(JSObject config);
  external void encode(_AudioData data);
  external JSPromise<JSAny?> flush();
  external void close();
  external String get state;
}

@JS('VideoFrame')
extension type _VideoFrame._(JSObject _) implements JSObject {
  external factory _VideoFrame(JSArrayBuffer data, JSObject init);
  external void close();
}

@JS('AudioData')
extension type _AudioData._(JSObject _) implements JSObject {
  external factory _AudioData(JSObject init);
  external void close();
}

extension type _Muxer._(JSObject _) implements JSObject {
  external void addVideoChunk(JSObject chunk, JSAny? meta);
  external void addAudioChunk(JSObject chunk, JSAny? meta);
  external void finalize();
}

extension type _ArrayBufferTarget._(JSObject _) implements JSObject {
  external JSArrayBuffer? get buffer;
}

// --- Loading the vendored muxer on first use ---------------------------------------------------------

/// The vendored mp4-muxer is a deferred library: a separate chunk fetched on first use, so it is not part of the
/// first-route download.
Future<void>? _muxerLoad;

Future<void> _ensureMuxer() {
  if (globalContext.has('Mp4Muxer')) return Future.value();
  return _muxerLoad ??= () async {
    try {
      await vendor.loadLibrary();
      final source = vendor.mp4MuxerSource;
      // The bundle declares `var Mp4Muxer`; publish it on globalThis so it is reachable from any script scope.
      final blob = web.Blob(['$source\n;globalThis.Mp4Muxer = Mp4Muxer;'.toJS].toJS, web.BlobPropertyBag(type: 'text/javascript'));
      final url = web.URL.createObjectURL(blob);
      final script = web.document.createElement('script') as web.HTMLScriptElement..src = url;
      final done = Completer<void>();
      script.onload = ((web.Event _) => done.complete()).toJS;
      script.onerror = ((web.Event _) => done.completeError(const EncoderException('muxer_load_failed'))).toJS;
      web.document.head!.append(script);
      try {
        await done.future;
      } finally {
        web.URL.revokeObjectURL(url);
      }
      if (!globalContext.has('Mp4Muxer')) throw const EncoderException('muxer_load_failed');
    } on Object {
      _muxerLoad = null;
      rethrow;
    }
  }();
}

JSObject _jsObject(Map<String, Object?> map) => map.jsify()! as JSObject;

/// Microseconds per step: one video frame and one second of audio.
const int _stepMicros = 1000000;

/// A key frame every this many video frames (seconds).
const int _keyFrameEvery = 10;

class WebTurnVideoEncoder implements TurnVideoEncoder {
  EncoderTierSpec? _tier;
  _VideoEncoder? _video;
  _AudioEncoder? _audio;
  _Muxer? _muxer;
  _ArrayBufferTarget? _target;
  Object? _error;
  int _videoFrames = 0;
  int _audioSeconds = 0;

  @override
  Future<void> setup(EncoderTierSpec tier) async {
    await abort();
    if (!globalContext.has('VideoEncoder') || !globalContext.has('AudioEncoder')) {
      throw const EncoderException('encoder_unsupported');
    }
    await _ensureMuxer();
    final lib = globalContext['Mp4Muxer']! as JSObject;
    final target = (lib['ArrayBufferTarget']! as JSFunction).callAsConstructor<_ArrayBufferTarget>();
    final muxer = (lib['Muxer']! as JSFunction).callAsConstructor<_Muxer>(
      _jsObject({
        'video': {'codec': 'avc', 'width': tier.width, 'height': tier.height},
        'audio': {'codec': 'opus', 'numberOfChannels': 1, 'sampleRate': TurnAudioFormat.sampleRate},
        'fastStart': 'in-memory',
        'firstTimestampBehavior': 'offset',
      })..['target'] = target,
    );

    void onError(JSAny? e) => _error ??= const EncoderException('encoder_failed');

    final video = _VideoEncoder(
      JSObject()
        ..['output'] = ((JSObject chunk, JSAny? meta) => muxer.addVideoChunk(chunk, meta)).toJS
        ..['error'] = onError.toJS,
    );
    final audio = _AudioEncoder(
      JSObject()
        ..['output'] = ((JSObject chunk, JSAny? meta) => muxer.addAudioChunk(chunk, meta)).toJS
        ..['error'] = onError.toJS,
    );
    try {
      video.configure(
        _jsObject({
          'codec': 'avc1.42001f', // H.264 constrained baseline, level 3.1
          'width': tier.width,
          'height': tier.height,
          'bitrate': tier.videoBitrate,
          'framerate': 1,
          'hardwareAcceleration': 'no-preference',
          'latencyMode': 'quality',
          'avc': {'format': 'avc'}, // length-prefixed NAL units, as MP4 needs
        }),
      );
      audio.configure(
        _jsObject({
          'codec': 'opus',
          'sampleRate': TurnAudioFormat.sampleRate,
          'numberOfChannels': 1,
          'bitrate': tier.audioBitrate,
        }),
      );
    } on Object {
      _closeQuietly(video, audio);
      throw const EncoderException('encoder_setup_failed');
    }
    _tier = tier;
    _video = video;
    _audio = audio;
    _muxer = muxer;
    _target = target;
    _error = null;
    _videoFrames = 0;
    _audioSeconds = 0;
  }

  @override
  Future<void> appendVideoFrame(Uint8List rgba) async {
    final tier = _require();
    if (rgba.length != tier.frameBytes) throw ArgumentError.value(rgba.length, 'rgba', 'expected ${tier.frameBytes} bytes');
    final frame = _VideoFrame(
      Uint8List.fromList(rgba).buffer.toJS,
      _jsObject({
        'format': 'RGBA',
        'codedWidth': tier.width,
        'codedHeight': tier.height,
        'timestamp': _videoFrames * _stepMicros,
        'duration': _stepMicros,
      }),
    );
    try {
      _video!.encode(frame, _jsObject({'keyFrame': _videoFrames % _keyFrameEvery == 0}));
    } finally {
      frame.close();
    }
    _videoFrames++;
    _throwIfFailed();
  }

  @override
  Future<void> appendAudioFrame(Uint8List pcm16Mono16k) async {
    _require();
    if (pcm16Mono16k.length != TurnAudioFormat.bytesPerSecond) {
      throw ArgumentError.value(pcm16Mono16k.length, 'pcm16Mono16k', 'expected ${TurnAudioFormat.bytesPerSecond} bytes');
    }
    final data = _AudioData(
      _jsObject({
        'format': 's16',
        'sampleRate': TurnAudioFormat.sampleRate,
        'numberOfFrames': TurnAudioFormat.sampleRate,
        'numberOfChannels': 1,
        'timestamp': _audioSeconds * _stepMicros,
      })..['data'] = Uint8List.fromList(pcm16Mono16k).toJS,
    );
    try {
      _audio!.encode(data);
    } finally {
      data.close();
    }
    _audioSeconds++;
    _throwIfFailed();
  }

  @override
  Future<Uint8List> finish() async {
    _require();
    try {
      await _video!.flush().toDart;
      await _audio!.flush().toDart;
      _throwIfFailed();
      _muxer!.finalize();
      final buffer = _target!.buffer;
      if (buffer == null) throw const EncoderException('encoder_failed');
      return buffer.toDart.asUint8List();
    } on EncoderException {
      rethrow;
    } on Object {
      throw const EncoderException('encoder_failed');
    } finally {
      _closeQuietly(_video, _audio);
      _reset();
    }
  }

  @override
  Future<void> abort() async {
    _closeQuietly(_video, _audio);
    _reset();
  }

  EncoderTierSpec _require() {
    final tier = _tier;
    if (tier == null) throw StateError('encoder_not_set_up');
    return tier;
  }

  void _throwIfFailed() {
    if (_error != null) {
      _closeQuietly(_video, _audio);
      _reset();
      throw const EncoderException('encoder_failed');
    }
  }

  void _reset() {
    _tier = null;
    _video = null;
    _audio = null;
    _muxer = null;
    _target = null;
  }

  static void _closeQuietly(_VideoEncoder? video, _AudioEncoder? audio) {
    try {
      if (video != null && video.state != 'closed') video.close();
    } on Object {
      // already closed
    }
    try {
      if (audio != null && audio.state != 'closed') audio.close();
    } on Object {
      // already closed
    }
  }
}
