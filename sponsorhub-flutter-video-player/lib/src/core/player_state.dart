import 'package:flutter/foundation.dart';

import 'player_error.dart';

/// High-level lifecycle status of [SponsorHubPlayerController].
enum PlayerStatus {
  uninitialized,
  initializing,
  ready,
  playing,
  paused,
  buffering,
  completed,
  error,
  disposed,
}

/// Immutable snapshot of observable player state.
@immutable
class SponsorHubPlayerState {
  const SponsorHubPlayerState({
    this.status = PlayerStatus.uninitialized,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.volume = 1.0,
    this.playbackSpeed = 1.0,
    this.isFullscreen = false,
    this.aspectRatio,
    this.error,
  });

  final PlayerStatus status;
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final double volume;
  final double playbackSpeed;
  final bool isFullscreen;
  final double? aspectRatio;
  final PlayerError? error;

  bool get isInitialized =>
      status != PlayerStatus.uninitialized &&
      status != PlayerStatus.initializing &&
      status != PlayerStatus.disposed;

  bool get isPlaying => status == PlayerStatus.playing;
  bool get isBuffering => status == PlayerStatus.buffering;
  bool get hasError => status == PlayerStatus.error && error != null;
  bool get isDisposed => status == PlayerStatus.disposed;

  SponsorHubPlayerState copyWith({
    PlayerStatus? status,
    Duration? position,
    Duration? duration,
    Duration? buffered,
    double? volume,
    double? playbackSpeed,
    bool? isFullscreen,
    double? aspectRatio,
    PlayerError? error,
    bool clearError = false,
  }) {
    return SponsorHubPlayerState(
      status: status ?? this.status,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      buffered: buffered ?? this.buffered,
      volume: volume ?? this.volume,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
