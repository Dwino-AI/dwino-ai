// Plays one WAV chunk at a time with a single output player (design "Speech output"). The WAV bytes stay in
// memory.
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:dwino_ai/features/tutor/speech/speech_types.dart';

class AudioplayersChunkPlayer implements ChunkPlayer {
  AudioPlayer? _player;
  Completer<void>? _playing;
  StreamSubscription<void>? _done;

  AudioPlayer _ensure() {
    final existing = _player;
    if (existing != null) return existing;
    final player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    // Speech stays in the communication stream, so the recorder's echo cancellation can use it as its reference.
    unawaited(
      player.setAudioContext(
        AudioContextConfig(
          route: AudioContextConfigRoute.speaker,
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      ),
    );
    _done = player.onPlayerComplete.listen((_) => _finish());
    return _player = player;
  }

  void _finish() {
    final c = _playing;
    _playing = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  @override
  Future<void> play(SynthesizedChunk chunk) async {
    final player = _ensure();
    final done = _playing = Completer<void>();
    await player.play(BytesSource(chunk.wav, mimeType: 'audio/wav'));
    await done.future;
  }

  @override
  Future<void> stop() async {
    _finish();
    await _player?.stop();
  }

  Future<void> dispose() async {
    await _done?.cancel();
    _finish();
    final p = _player;
    _player = null;
    await p?.dispose();
  }
}
