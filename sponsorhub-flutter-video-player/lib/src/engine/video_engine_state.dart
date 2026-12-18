import 'package:flutter/foundation.dart';

import '../core/player_error.dart';

/// Immutable playback snapshot emitted by any [VideoEngine] adapter.
@immutable
class VideoEngineSnapshot {
  const VideoEngineSnapshot({
    this.isInitialized = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isCompleted = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.aspectRatio,
    this.error,
  });

  final bool isInitialized;
  final bool isPlaying;
  final bool isBuffering;
  final bool isCompleted;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final double? aspectRatio;
  final PlayerError? error;

  VideoEngineSnapshot copyWith({
    bool? isInitialized,
    bool? isPlaying,
    bool? isBuffering,
    bool? isCompleted,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    double? aspectRatio,
    PlayerError? error,
    bool clearError = false,
  }) {
    return VideoEngineSnapshot(
      isInitialized: isInitialized ?? this.isInitialized,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      isCompleted: isCompleted ?? this.isCompleted,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
