import 'package:flutter/foundation.dart';

import '../engine/video_engine_factory.dart';

/// Configuration options for [SponsorHubPlayerController] and [SponsorHubPlayer].
@immutable
class SponsorHubPlayerConfiguration {
  SponsorHubPlayerConfiguration({
    this.autoplay = false,
    this.looping = false,
    this.initialPosition = Duration.zero,
    this.initialVolume = 1.0,
    this.initialPlaybackSpeed = 1.0,
    this.aspectRatio,
    this.showControls = true,
    this.controlsAutoHide = true,
    this.controlsAutoHideDuration = const Duration(seconds: 3),
    this.allowFullscreen = true,
    this.allowSeeking = true,
    this.allowVolumeControl = true,
    this.allowPlaybackSpeedControl = true,
    this.pauseOnBackground = true,
    this.resumeOnForeground = false,
    this.engineType = VideoEngineType.auto,
  }) {
    validate();
  }

  final bool autoplay;
  final bool looping;
  final Duration initialPosition;
  final double initialVolume;
  final double initialPlaybackSpeed;
  final double? aspectRatio;
  final bool showControls;
  final bool controlsAutoHide;
  final Duration controlsAutoHideDuration;
  final bool allowFullscreen;
  final bool allowSeeking;
  final bool allowVolumeControl;
  final bool allowPlaybackSpeedControl;
  final bool pauseOnBackground;
  final bool resumeOnForeground;
  final VideoEngineType engineType;

  /// Validates all numeric and duration bounds.
  void validate() {
    if (initialPosition.isNegative) {
      throw ArgumentError.value(
        initialPosition,
        'initialPosition',
        'initialPosition cannot be negative.',
      );
    }
    if (initialVolume < 0.0 || initialVolume > 1.0 || initialVolume.isNaN) {
      throw ArgumentError.value(
        initialVolume,
        'initialVolume',
        'initialVolume must be between 0.0 and 1.0.',
      );
    }
    if (initialPlaybackSpeed <= 0.0 ||
        initialPlaybackSpeed > 4.0 ||
        initialPlaybackSpeed.isNaN) {
      throw ArgumentError.value(
        initialPlaybackSpeed,
        'initialPlaybackSpeed',
        'initialPlaybackSpeed must be > 0.0 and <= 4.0.',
      );
    }
    if (aspectRatio != null &&
        (aspectRatio! <= 0.0 ||
            aspectRatio!.isNaN ||
            aspectRatio!.isInfinite)) {
      throw ArgumentError.value(
        aspectRatio,
        'aspectRatio',
        'aspectRatio must be a positive finite number.',
      );
    }
    if (controlsAutoHideDuration <= Duration.zero) {
      throw ArgumentError.value(
        controlsAutoHideDuration,
        'controlsAutoHideDuration',
        'controlsAutoHideDuration must be greater than zero.',
      );
    }
  }
}
