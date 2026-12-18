import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/player_error.dart';
import '../../core/video_source.dart';
import '../video_engine.dart';
import '../video_engine_state.dart';

/// [VideoEngine] adapter backed by `media_kit` (`libmpv` / FFmpeg).
///
/// Recommended on Android and iOS for native WEBM (VP8/VP9/AV1) and MP4 playback.
class MediaKitEngine implements VideoEngine {
  static bool _mediaKitInitialized = false;

  Player? _player;
  VideoController? _videoController;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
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
        message: 'Cannot initialize a disposed MediaKitEngine.',
        isRecoverable: false,
      );
    }
    if (_isInitializing) {
      return;
    }

    _isInitializing = true;
    try {
      if (!_mediaKitInitialized) {
        MediaKit.ensureInitialized();
        _mediaKitInitialized = true;
      }

      await _disposePlayerOnly();

      final player = Player();
      final videoController = VideoController(player);
      _player = player;
      _videoController = videoController;

      _bindStreams(player);

      final media = _buildMedia(source);
      await player.setPlaylistMode(
        looping ? PlaylistMode.single : PlaylistMode.none,
      );
      await player.setVolume((volume.clamp(0.0, 1.0)) * 100.0);
      await player.setRate(playbackSpeed);
      await player.open(media, play: false);

      if (_disposed) {
        await _disposePlayerOnly();
        return;
      }

      _updateSnapshot(
          _snapshot.copyWith(isInitialized: true, clearError: true));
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

  Media _buildMedia(VideoSource source) {
    return switch (source.type) {
      VideoSourceType.network => Media(
          source.uri,
          httpHeaders: source.headers.isEmpty ? null : source.headers,
        ),
      VideoSourceType.asset => Media('asset:///${source.uri}'),
      VideoSourceType.file => kIsWeb
          ? throw const PlayerError(
              code: PlayerErrorCode.unsupportedPlatform,
              message: 'Local file playback is not supported on Web.',
              isRecoverable: false,
            )
          : Media(source.uri),
    };
  }

  void _bindStreams(Player player) {
    _subscriptions.add(
      player.stream.playing.listen((playing) {
        _updateSnapshot(_snapshot.copyWith(isPlaying: playing));
      }),
    );
    _subscriptions.add(
      player.stream.buffering.listen((buffering) {
        _updateSnapshot(_snapshot.copyWith(isBuffering: buffering));
      }),
    );
    _subscriptions.add(
      player.stream.completed.listen((completed) {
        _updateSnapshot(_snapshot.copyWith(isCompleted: completed));
      }),
    );
    _subscriptions.add(
      player.stream.position.listen((position) {
        _updateSnapshot(_snapshot.copyWith(position: position));
      }),
    );
    _subscriptions.add(
      player.stream.duration.listen((duration) {
        _updateSnapshot(_snapshot.copyWith(duration: duration));
      }),
    );
    _subscriptions.add(
      player.stream.buffer.listen((buffered) {
        _updateSnapshot(_snapshot.copyWith(bufferedPosition: buffered));
      }),
    );
    _subscriptions.add(
      player.stream.width.listen((w) {
        final h = player.state.height;
        if (w != null && h != null && w > 0 && h > 0) {
          _updateSnapshot(_snapshot.copyWith(aspectRatio: w / h));
        }
      }),
    );
    _subscriptions.add(
      player.stream.error.listen((message) {
        if (message.trim().isNotEmpty) {
          _emitError(_mapError(message));
        }
      }),
    );
  }

  void _updateSnapshot(VideoEngineSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    if (!_stateController.isClosed) {
      _stateController.add(_snapshot);
    }
  }

  void _emitError(PlayerError error) {
    _updateSnapshot(_snapshot.copyWith(error: error, isPlaying: false));
  }

  PlayerError _mapError(Object raw, {bool isInit = false}) {
    final text = raw.toString().toLowerCase();
    if (text.contains('http') ||
        text.contains('network') ||
        text.contains('connection') ||
        text.contains('404')) {
      return const PlayerError(
        code: PlayerErrorCode.networkFailure,
        message: 'Unable to load video due to a network error.',
      );
    }
    if (text.contains('codec') ||
        text.contains('format') ||
        text.contains('demux')) {
      return const PlayerError(
        code: PlayerErrorCode.unsupportedFormat,
        message: 'The video format or codec is not supported.',
      );
    }
    return PlayerError(
      code: isInit
          ? PlayerErrorCode.engineInitializationFailure
          : PlayerErrorCode.playbackFailure,
      message: isInit
          ? 'Failed to initialize media_kit playback.'
          : 'An error occurred during video playback.',
    );
  }

  @override
  Future<void> play() async {
    final player = _player;
    if (_disposed || player == null) return;
    await player.play();
  }

  @override
  Future<void> pause() async {
    final player = _player;
    if (_disposed || player == null) return;
    await player.pause();
  }

  @override
  Future<void> seekTo(Duration position) async {
    final player = _player;
    if (_disposed || player == null) return;
    await player.seek(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    final player = _player;
    if (_disposed || player == null) return;
    await player.setVolume(volume.clamp(0.0, 1.0) * 100.0);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    final player = _player;
    if (_disposed || player == null) return;
    await player.setRate(speed);
  }

  @override
  Widget buildView(BuildContext context, {BoxFit fit = BoxFit.contain}) {
    final vc = _videoController;
    if (vc == null || !_snapshot.isInitialized) {
      return const SizedBox.shrink();
    }
    return Video(
      controller: vc,
      fit: fit,
      controls: NoVideoControls,
    );
  }

  Future<void> _disposePlayerOnly() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    _videoController = null;

    final existing = _player;
    _player = null;
    if (existing != null) {
      await existing.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _disposePlayerOnly();
    await _stateController.close();
  }
}
