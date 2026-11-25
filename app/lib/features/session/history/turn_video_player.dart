// A Student_Turn video in the session history, fetched only when the Student starts it (Requirement 54.4).
import 'dart:async';

import 'package:dwino_ai/core/data/repositories/repository_providers.dart';
import 'package:dwino_ai/core/design/tokens.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/features/session/history/turn_video_source.dart';
import 'package:dwino_ai/features/tutor/board/model/geometry.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:video_player/video_player.dart';

enum _Load { idle, loading, ready, failed }

class TurnVideoPlayer extends ConsumerStatefulWidget {
  final String sessionId;

  /// Sequence number of the Student_Turn; its video is stored under it.
  final int seq;
  const TurnVideoPlayer({super.key, required this.sessionId, required this.seq});

  @override
  ConsumerState<TurnVideoPlayer> createState() => _TurnVideoPlayerState();
}

class _TurnVideoPlayerState extends ConsumerState<TurnVideoPlayer> {
  _Load _load = _Load.idle;
  TurnVideoSource? _source;

  Future<void> _start() async {
    setState(() => _load = _Load.loading);
    TurnVideoSource? source;
    try {
      final bytes = await ref.read(eventRepositoryProvider).loadHeavy(widget.sessionId, widget.seq);
      if (bytes == null) throw StateError('missing');
      source = await openTurnVideo(bytes, '${widget.sessionId}_${widget.seq}');
      await source.controller.initialize();
      if (!mounted) {
        unawaited(source.dispose());
        return;
      }
      _source = source;
      setState(() => _load = _Load.ready);
      await source.controller.play();
    } on Object {
      if (source != null) unawaited(source.dispose());
      if (mounted) setState(() => _load = _Load.failed);
    }
  }

  @override
  void dispose() {
    unawaited(_source?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tr.history;
    final controller = _source?.controller;
    final ratio = controller != null && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : BoardSpec.width / BoardSpec.height;
    final Widget body = switch (_load) {
      _Load.idle => Center(
        child: IconButton.filledTonal(
          tooltip: t.playVideo,
          iconSize: 32,
          icon: const Icon(Symbols.play_arrow),
          onPressed: _start,
        ),
      ),
      _Load.loading => const Center(child: CircularProgressIndicator()),
      _Load.failed => Center(
        child: Padding(
          padding: const EdgeInsets.all(DwinoSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.videocam_off, color: c.textSecondary),
              const SizedBox(height: DwinoSpacing.xs),
              Text(t.videoFailed, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              TextAction(label: context.tr.common.retry, onPressed: _start),
            ],
          ),
        ),
      ),
      _Load.ready => _Controls(controller: controller!),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(DwinoRadius.sm),
      child: AspectRatio(
        aspectRatio: ratio,
        child: ColoredBox(color: c.surfaceSunken, child: body),
      ),
    );
  }
}

/// The video with a play or pause button and a seek bar.
class _Controls extends StatelessWidget {
  final VideoPlayerController controller;
  const _Controls({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.tr.history;
    return Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(controller),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(
            color: c.surfaceRaised.withValues(alpha: 0.85),
            child: Row(
              children: [
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final ended = value.position >= value.duration && value.duration > Duration.zero;
                    return IconAction(
                      icon: value.isPlaying ? Symbols.pause : (ended ? Symbols.replay : Symbols.play_arrow),
                      tooltip: value.isPlaying ? t.pause : t.play,
                      onPressed: () {
                        if (value.isPlaying) {
                          controller.pause();
                        } else {
                          if (ended) controller.seekTo(Duration.zero);
                          controller.play();
                        }
                      },
                    );
                  },
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: DwinoSpacing.md),
                    child: VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: DwinoSpacing.md),
                      colors: VideoProgressColors(
                        playedColor: c.brand,
                        bufferedColor: c.hairline,
                        backgroundColor: c.surfaceSunken,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
