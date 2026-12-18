import 'package:flutter/foundation.dart';

import 'player_error.dart';
import 'player_state.dart';

/// Base event emitted by [SponsorHubPlayerController.events].
///
/// Serves as the clean extension boundary for future Phase 5 ad scheduling
/// without coupling the core player to advertisement logic.
@immutable
sealed class PlayerEvent {
  const PlayerEvent({required this.timestamp});

  final DateTime timestamp;
}

final class PlayerInitializedEvent extends PlayerEvent {
  const PlayerInitializedEvent({
    required super.timestamp,
    required this.duration,
  });

  final Duration duration;
}

final class PlayerStateChangedEvent extends PlayerEvent {
  const PlayerStateChangedEvent({
    required super.timestamp,
    required this.previous,
    required this.current,
  });

  final PlayerStatus previous;
  final PlayerStatus current;
}

final class PlayerPositionChangedEvent extends PlayerEvent {
  const PlayerPositionChangedEvent({
    required super.timestamp,
    required this.position,
    required this.duration,
  });

  final Duration position;
  final Duration duration;
}

final class PlayerSeekEvent extends PlayerEvent {
  const PlayerSeekEvent({
    required super.timestamp,
    required this.from,
    required this.to,
  });

  final Duration from;
  final Duration to;
}

final class PlayerCompletedEvent extends PlayerEvent {
  const PlayerCompletedEvent({required super.timestamp});
}

final class PlayerFullscreenChangedEvent extends PlayerEvent {
  const PlayerFullscreenChangedEvent({
    required super.timestamp,
    required this.isFullscreen,
  });

  final bool isFullscreen;
}

final class PlayerErrorEvent extends PlayerEvent {
  const PlayerErrorEvent({
    required super.timestamp,
    required this.error,
  });

  final PlayerError error;
}
