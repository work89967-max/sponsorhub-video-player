import 'dart:async';

import 'package:flutter/material.dart';

import '../core/player_controller.dart';
import '../core/player_state.dart';
import '../utils/duration_formatter.dart';
import 'player_progress_bar.dart';

/// Original SponsorHub YouTube-like responsive control overlay.
class PlayerControls extends StatelessWidget {
  const PlayerControls({
    super.key,
    required this.controller,
    required this.state,
    required this.visible,
    required this.onInteraction,
    required this.onToggleFullscreen,
  });

  final SponsorHubPlayerController controller;
  final SponsorHubPlayerState state;
  final bool visible;
  final VoidCallback onInteraction;
  final VoidCallback onToggleFullscreen;

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    final config = controller.configuration;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x66000000),
                Color(0x00000000),
                Color(0xAA000000),
              ],
              stops: [0.0, 0.45, 1.0],
            ),
          ),
          child: Stack(
            children: [
              // Center Play/Pause/Replay
              Center(
                child: IconButton(
                  key: const Key('sponsorhub_center_play_pause'),
                  iconSize: 52,
                  color: Colors.white,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x73000000),
                  ),
                  onPressed: () {
                    onInteraction();
                    unawaited(controller.togglePlayPause());
                  },
                  icon: Icon(_centerIcon(state.status)),
                ),
              ),

              // Bottom Control Bar
              Positioned(
                left: 8,
                right: 8,
                bottom: 4,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlayerProgressBar(
                        position: state.position,
                        duration: state.duration,
                        buffered: state.buffered,
                        allowSeeking: config.allowSeeking,
                        onDragStart: onInteraction,
                        onDragEnd: onInteraction,
                        onSeek: (target) {
                          onInteraction();
                          unawaited(controller.seekTo(target));
                        },
                      ),
                      Row(
                        children: [
                          IconButton(
                            key: const Key('sponsorhub_bottom_play_pause'),
                            iconSize: 22,
                            color: Colors.white,
                            onPressed: () {
                              onInteraction();
                              unawaited(controller.togglePlayPause());
                            },
                            icon: Icon(
                              state.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                          if (config.allowVolumeControl)
                            IconButton(
                              key: const Key('sponsorhub_volume_toggle'),
                              iconSize: 20,
                              color: Colors.white,
                              onPressed: () {
                                onInteraction();
                                unawaited(
                                  controller.setVolume(
                                    state.volume > 0 ? 0.0 : 1.0,
                                  ),
                                );
                              },
                              icon: Icon(
                                state.volume > 0
                                    ? Icons.volume_up_rounded
                                    : Icons.volume_off_rounded,
                              ),
                            ),
                          Text(
                            '${DurationFormatter.format(state.position)} / ${DurationFormatter.format(state.duration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Spacer(),
                          if (config.allowPlaybackSpeedControl)
                            PopupMenuButton<double>(
                              key: const Key('sponsorhub_speed_selector'),
                              initialValue: state.playbackSpeed,
                              onOpened: onInteraction,
                              onSelected: (speed) {
                                onInteraction();
                                unawaited(controller.setPlaybackSpeed(speed));
                              },
                              itemBuilder: (context) => _speedOptions
                                  .map(
                                    (s) => PopupMenuItem<double>(
                                      value: s,
                                      child: Text('${s}x'),
                                    ),
                                  )
                                  .toList(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                child: Text(
                                  '${state.playbackSpeed}x',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          if (config.allowFullscreen)
                            IconButton(
                              key: const Key('sponsorhub_fullscreen_toggle'),
                              iconSize: 22,
                              color: Colors.white,
                              onPressed: () {
                                onInteraction();
                                onToggleFullscreen();
                              },
                              icon: Icon(
                                state.isFullscreen
                                    ? Icons.fullscreen_exit_rounded
                                    : Icons.fullscreen_rounded,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _centerIcon(PlayerStatus status) {
    return switch (status) {
      PlayerStatus.playing => Icons.pause_rounded,
      PlayerStatus.completed => Icons.replay_rounded,
      _ => Icons.play_arrow_rounded,
    };
  }
}
