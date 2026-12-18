import 'package:flutter/foundation.dart';

/// Structured error categories emitted by the video player SDK.
enum PlayerErrorCode {
  invalidSource,
  networkFailure,
  unsupportedFormat,
  engineInitializationFailure,
  playbackFailure,
  unsupportedPlatform,
  disposedControllerAccess,
}

/// Safe, structured player error without internal secrets or stack traces.
@immutable
class PlayerError implements Exception {
  const PlayerError({
    required this.code,
    required this.message,
    this.isRecoverable = true,
  });

  final PlayerErrorCode code;
  final String message;
  final bool isRecoverable;

  @override
  String toString() => 'PlayerError(${code.name}): $message';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayerError &&
          other.code == code &&
          other.message == message &&
          other.isRecoverable == isRecoverable;

  @override
  int get hashCode => Object.hash(code, message, isRecoverable);
}
