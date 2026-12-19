import 'dart:async';
import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../core/player_error.dart';
import '../../core/video_source.dart';
import '../video_engine.dart';
import '../video_engine_state.dart';

/// [VideoEngine] adapter backed by Flutter's official `video_player` plugin.
class VideoPlayerEngine implements VideoEngine {
  VideoPlayerController? _controller;
  final StreamController<VideoEngineSnapshot> _stateController =
      StreamController<VideoEngineSnapshot>.broadcast();

  VideoEngineSnapshot _snapshot = const VideoEngineSnapshot();
  bool _disposed = false;
  bool _isInitializing = false;

  @override
  Stream<VideoEngineSnapshot> get stateStream => _stateController.stream;

  @override
  Duration get currentPosition => _snapshot.position;

  @override
  Duration get duration => _snapshot.duration;

  @override
  Duration get bufferedPosition => _snapshot.bufferedPosition;

  @override
  bool get isPlaying => _snapshot.isPlaying;

  @override
  bool get isBuffering => _snapshot.isBuffering;

  @override
  double? get aspectRatio => _snapshot.aspectRatio;

  @override
  Future<void> initialize(
    VideoSource source, {
    bool looping = false,
    double volume = 1.0,
    double playbackSpeed = 1.0,
  }) async {
    if (_disposed) {
      throw const PlayerError(
        code: PlayerErrorCode.disposedControllerAccess,
        message: 'Cannot initialize a disposed VideoPlayerEngine.',
        isRecoverable: false,
      );
    }
    if (_isInitializing) {
      return;
    }

    _isInitializing = true;
    try {
      await _disposeControllerOnly();

      final controller = _buildController(source);
      _controller = controller;
      controller.addListener(_onControllerTick);

      await controller.initialize();
      if (_disposed) {
        await _disposeControllerOnly();
        return;
      }

      await controller.setLooping(looping);
      await controller.setVolume(volume.clamp(0.0, 1.0));
      await controller.setPlaybackSpeed(playbackSpeed);

      _emitFromController(controller);
    } on PlayerError catch (error) {
      _emitError(error);
      rethrow;
    } catch (error) {
      final mapped = _mapError(error, isInit: true);
      _emitError(mapped);
      throw mapped;
    } finally {
      _isInitializing = false;
    }
  }

  VideoPlayerController _buildController(VideoSource source) {
    return switch (source.type) {
      VideoSourceType.network => VideoPlayerController.networkUrl(
          Uri.parse(source.uri),
          httpHeaders: source.headers,
        ),
      VideoSourceType.asset => VideoPlayerController.asset(
          source.uri,
          package: source.package,
        ),
      VideoSourceType.file => kIsWeb
          ? throw const PlayerError(
              code: PlayerErrorCode.unsupportedPlatform,
              message: 'Local file playback is not supported on Web.',
              isRecoverable: false,
            )
          : VideoPlayerController.file(io.File(source.uri)),
    };
  }

  void _onControllerTick() {
    final controller = _controller;
    if (_disposed || controller == null) {
      return;
    }
    _emitFromController(controller);
  }

  void _emitFromController(VideoPlayerController controller) {
    final value = controller.value;
    if (value.hasError) {
      _emitError(_mapError(value.errorDescription ?? 'Playback error'));
      return;
    }

    final maxBuffered = value.buffered.isEmpty
        ? Duration.zero
        : value.buffered.map((r) => r.end).reduce((a, b) => a > b ? a : b);

    final isCompleted = value.isInitialized &&
        value.duration > Duration.zero &&
        value.position >= value.duration - const Duration(milliseconds: 250) &&
        !value.isPlaying;

    _snapshot = VideoEngineSnapshot(
      isInitialized: value.isInitialized,
      isPlaying: value.isPlaying,
      isBuffering: value.isBuffering,
      isCompleted: isCompleted,
      position: value.position,
      duration: value.duration,
      bufferedPosition: maxBuffered,
      aspectRatio: value.aspectRatio > 0 ? value.aspectRatio : null,
    );

    if (!_stateController.isClosed) {
      _stateController.add(_snapshot);
    }
  }

  void _emitError(PlayerError error) {
    _snapshot = _snapshot.copyWith(error: error, isPlaying: false);
    if (!_stateController.isClosed) {
      _stateController.add(_snapshot);
    }
  }

  PlayerError _mapError(Object raw, {bool isInit = false}) {
    final text = raw.toString().toLowerCase();
    if (text.contains('404') ||
        text.contains('socket') ||
        text.contains('http') ||
        text.contains('network') ||
        text.contains('connection')) {
      return const PlayerError(
        code: PlayerErrorCode.networkFailure,
        message: 'Unable to load video due to a network error.',
      );
    }
    if (text.contains('format') ||
        text.contains('codec') ||
        text.contains('decoder') ||
        text.contains('webm')) {
      return const PlayerError(
        code: PlayerErrorCode.unsupportedFormat,
        message: 'The video format or codec is not supported on this device.',
      );
    }
    return PlayerError(
      code: isInit
          ? PlayerErrorCode.engineInitializationFailure
          : PlayerErrorCode.playbackFailure,
      message: isInit
          ? 'Failed to initialize video playback.'
          : 'An error occurred during video playback.',
    );
  }

  @override
  Future<void> play() async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.play();
  }

  @override
  Future<void> pause() async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.pause();
  }

  @override
  Future<void> seekTo(Duration position) async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.seekTo(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    final controller = _controller;
    if (_disposed || controller == null) return;
    await controller.setPlaybackSpeed(speed);
  }

  @override
  Widget buildView(BuildContext context, {BoxFit fit = BoxFit.contain}) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return FittedBox(
      fit: fit,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width:
            controller.value.size.width > 0 ? controller.value.size.width : 16,
        height:
            controller.value.size.height > 0 ? controller.value.size.height : 9,
        child: VideoPlayer(controller),
      ),
    );
  }

  Future<void> _disposeControllerOnly() async {
    final existing = _controller;
    _controller = null;
    if (existing != null) {
      existing.removeListener(_onControllerTick);
      await existing.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _disposeControllerOnly();
    await _stateController.close();
  }
}
