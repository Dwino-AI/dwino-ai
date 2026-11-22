// Native encoder: H.264 video and AAC audio muxed to MP4 by AVFoundation or MediaCodec (Requirement 23.2).
import 'dart:io';
import 'dart:typed_data';

import 'package:dwino_ai/features/tutor/capture/encoder/turn_video_encoder.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';
import 'package:path_provider/path_provider.dart';

TurnVideoEncoder createPlatformEncoder() => NativeTurnVideoEncoder();

/// Removes encode files and spool directories left by an earlier run (Requirement 23.8). Call at application start.
Future<void> cleanTurnEncodingFiles() => NativeTurnVideoEncoder.cleanTemp();

class NativeTurnVideoEncoder implements TurnVideoEncoder {
  static const String _prefix = 'dwino_turn_';

  /// The plugin is a singleton, so only one native encode can run at a time.
  static bool _busy = false;

  EncoderTierSpec? _tier;
  File? _file;
  bool _mine = false;

  static Future<void> cleanTemp() async {
    try {
      final dir = await getTemporaryDirectory();
      await for (final entity in dir.list()) {
        final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
        if (!name.startsWith(_prefix)) continue;
        try {
          await entity.delete(recursive: true); // encode files and per-turn spool directories
        } on Object {
          // in use or already gone
        }
      }
    } on Object {
      // Nothing to clean when the directory is unavailable.
    }
  }

  @override
  Future<void> setup(EncoderTierSpec tier) async {
    if (_mine) await abort();
    if (_busy) throw const EncoderException('encoder_busy');
    _busy = true;
    _mine = true;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$_prefix${DateTime.now().microsecondsSinceEpoch}.mp4');
      await FlutterQuickVideoEncoder.setLogLevel(LogLevel.none);
      await FlutterQuickVideoEncoder.setup(
        width: tier.width,
        height: tier.height,
        fps: 1, // one video frame and exactly one second of audio per step
        videoBitrate: tier.videoBitrate,
        profileLevel: ProfileLevel.mainAutoLevel,
        audioChannels: 1,
        audioBitrate: tier.audioBitrate,
        sampleRate: TurnAudioFormat.sampleRate,
        filepath: file.path,
      );
      _tier = tier;
      _file = file;
    } on PlatformException {
      _release();
      throw const EncoderException('encoder_setup_failed');
    } on Object {
      _release();
      rethrow;
    }
  }

  @override
  Future<void> appendVideoFrame(Uint8List rgba) async {
    final tier = _requireTier();
    if (rgba.length != tier.frameBytes) throw ArgumentError.value(rgba.length, 'rgba', 'expected ${tier.frameBytes} bytes');
    await _guard(() => FlutterQuickVideoEncoder.appendVideoFrame(rgba));
  }

  @override
  Future<void> appendAudioFrame(Uint8List pcm16Mono16k) async {
    _requireTier();
    if (pcm16Mono16k.length != TurnAudioFormat.bytesPerSecond) {
      throw ArgumentError.value(pcm16Mono16k.length, 'pcm16Mono16k', 'expected ${TurnAudioFormat.bytesPerSecond} bytes');
    }
    await _guard(() => FlutterQuickVideoEncoder.appendAudioFrame(pcm16Mono16k));
  }

  @override
  Future<Uint8List> finish() async {
    _requireTier();
    final file = _file!;
    try {
      await _guard(FlutterQuickVideoEncoder.finish);
      return await file.readAsBytes();
    } finally {
      _release();
      await _delete(file);
    }
  }

  @override
  Future<void> abort() async {
    final file = _file;
    if (_mine) {
      try {
        await FlutterQuickVideoEncoder.finish();
      } on Object {
        // The plugin may already be closed.
      }
    }
    _release();
    if (file != null) await _delete(file);
  }

  EncoderTierSpec _requireTier() {
    final tier = _tier;
    if (tier == null) throw StateError('encoder_not_set_up');
    return tier;
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException {
      await abort();
      throw const EncoderException('encoder_failed');
    }
  }

  void _release() {
    if (_mine) _busy = false;
    _mine = false;
    _tier = null;
    _file = null;
  }

  Future<void> _delete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // Removed by cleanTemp at the next start.
    }
  }
}
