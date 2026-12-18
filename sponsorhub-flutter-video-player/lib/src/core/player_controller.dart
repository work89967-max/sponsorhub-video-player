import 'dart:async';

import 'package:flutter/widgets.dart';

import '../engine/video_engine.dart';
import '../engine/video_engine_controller.dart';
import '../engine/video_engine_factory.dart';
import '../engine/video_engine_state.dart';
import 'player_configuration.dart';
import 'player_error.dart';
import 'player_event.dart';
import 'player_state.dart';
import 'video_source.dart';

/// Public controller managing video playback, state, lifecycle, and events.
class SponsorHubPlayerController extends ChangeNotifier {
  SponsorHubPlayerController({
    SponsorHubPlayerConfiguration? configuration,
    VideoEngineFactory? engineFactory,
    VideoEngine? engine,
  })  : configuration = configuration ?? SponsorHubPlayerConfiguration(),
        _engineFactory = engineFactory ?? const VideoEngineFactory(),
        _injectedEngine = engine {
    _state = SponsorHubPlayerState(
      volume: this.configuration.initialVolume,
      playbackSpeed: this.configuration.initialPlaybackSpeed,
      aspectRatio: this.configuration.aspectRatio,
    );
  }

  final SponsorHubPlayerConfiguration configuration;
  final VideoEngineFactory _engineFactory;
  final VideoEngine? _injectedEngine;

  final StreamController<PlayerEvent> _eventController =
      StreamController<PlayerEvent>.broadcast();

  SponsorHubPlayerState _state = const SponsorHubPlayerState();
  VideoEngineController? _engineController;
  VideoSource? _currentSource;
  int _initEpoch = 0;
  bool _isInitializing = false;

  /// Current immutable player state.
  SponsorHubPlayerState get state => _state;

  /// Current video source, if initialized.
  VideoSource? get currentSource => _currentSource;

  /// Broadcast stream of structured playback lifecycle events (extension point for Phase 5).
  Stream<PlayerEvent> get events => _eventController.stream;

  /// Initializes playback for [source].
  Future<void> initialize(VideoSource source) async {
    if (_state.isDisposed) {
      throw const PlayerError(
        code: PlayerErrorCode.disposedControllerAccess,
        message: 'Cannot initialize a disposed SponsorHubPlayerController.',
        isRecoverable: false,
      );
    }

    if (_isInitializing && _currentSource == source) {
      return;
    }

    final epoch = ++_initEpoch;
    _isInitializing = true;
    _currentSource = source;

    _updateState(
      _state.copyWith(
        status: PlayerStatus.initializing,
        position: Duration.zero,
        duration: Duration.zero,
        buffered: Duration.zero,
        clearError: true,
      ),
    );

    try {
      await _disposeEngineOnly();
      if (_state.isDisposed || epoch != _initEpoch) return;

      final engine =
          _injectedEngine ?? _engineFactory.create(configuration.engineType);
      final coordinator = VideoEngineController(engine: engine);
      _engineController = coordinator;
      coordinator.listen((snapshot) => _onEngineSnapshot(epoch, snapshot));

      await engine.initialize(
        source,
        looping: configuration.looping,
        volume: _state.volume,
        playbackSpeed: _state.playbackSpeed,
      );

      if (_state.isDisposed || epoch != _initEpoch) {
        await _disposeEngineOnly();
        return;
      }

      if (configuration.initialPosition > Duration.zero) {
        await engine.seekTo(configuration.initialPosition);
      }

      if (_state.status != PlayerStatus.error) {
        _updateState(
          _state.copyWith(
            status: PlayerStatus.ready,
            duration: engine.duration,
            aspectRatio: configuration.aspectRatio ?? engine.aspectRatio,
            clearError: true,
          ),
        );
        _emitEvent(
          PlayerInitializedEvent(
            timestamp: DateTime.now().toUtc(),
            duration: engine.duration,
          ),
        );
      }

      if (configuration.autoplay && !_state.isDisposed && epoch == _initEpoch) {
        await play();
      }
    } on PlayerError catch (error) {
      if (!_state.isDisposed && epoch == _initEpoch) {
        _handleError(error);
      }
    } catch (_) {
      if (!_state.isDisposed && epoch == _initEpoch) {
        _handleError(
          const PlayerError(
            code: PlayerErrorCode.engineInitializationFailure,
            message: 'Failed to initialize video playback.',
          ),
        );
      }
    } finally {
      if (epoch == _initEpoch) {
        _isInitializing = false;
      }
    }
  }

  /// Starts or resumes playback.
  Future<void> play() async {
    final engine = _activeEngine;
    if (engine == null || !_state.isInitialized) return;
    await engine.play();
    if (_state.status != PlayerStatus.playing && !_state.isDisposed) {
      _updateState(_state.copyWith(status: PlayerStatus.playing));
    }
  }

  /// Pauses playback.
  Future<void> pause() async {
    final engine = _activeEngine;
    if (engine == null || !_state.isInitialized) return;
    await engine.pause();
    if (_state.status == PlayerStatus.playing && !_state.isDisposed) {
      _updateState(_state.copyWith(status: PlayerStatus.paused));
    }
  }

  /// Toggles between playing and paused states.
  Future<void> togglePlayPause() async {
    if (_state.isDisposed || !_state.isInitialized) return;
    if (_state.isPlaying) {
      await pause();
    } else {
      if (_state.status == PlayerStatus.completed) {
        await seekTo(Duration.zero);
      }
      await play();
    }
  }

  /// Seeks to [position] (clamped within `[Duration.zero, duration]`).
  Future<void> seekTo(Duration position) async {
    final engine = _activeEngine;
    if (engine == null || !_state.isInitialized) return;
    if (!configuration.allowSeeking) return;

    final maxDuration = _state.duration;
    var target = position.isNegative ? Duration.zero : position;
    if (maxDuration > Duration.zero && target > maxDuration) {
      target = maxDuration;
    }

    final from = _state.position;
    await engine.seekTo(target);
    if (!_state.isDisposed) {
      _updateState(_state.copyWith(position: target));
      _emitEvent(
        PlayerSeekEvent(
          timestamp: DateTime.now().toUtc(),
          from: from,
          to: target,
        ),
      );
    }
  }

  /// Sets playback volume between `0.0` and `1.0`.
  Future<void> setVolume(double volume) async {
    if (_state.isDisposed) return;
    final clamped = volume.clamp(0.0, 1.0);
    await _activeEngine?.setVolume(clamped);
    if (!_state.isDisposed) {
      _updateState(_state.copyWith(volume: clamped));
    }
  }

  /// Sets playback speed (`> 0.0` and `<= 4.0`).
  Future<void> setPlaybackSpeed(double speed) async {
    if (_state.isDisposed) return;
    if (speed <= 0.0 || speed > 4.0 || speed.isNaN) {
      throw ArgumentError.value(
          speed, 'speed', 'Speed must be > 0.0 and <= 4.0.');
    }
    await _activeEngine?.setPlaybackSpeed(speed);
    if (!_state.isDisposed) {
      _updateState(_state.copyWith(playbackSpeed: speed));
    }
  }

  /// Marks player as entering fullscreen mode.
  void enterFullscreen() {
    if (_state.isDisposed || !configuration.allowFullscreen) return;
    if (_state.isFullscreen) return;
    _updateState(_state.copyWith(isFullscreen: true));
    _emitEvent(
      PlayerFullscreenChangedEvent(
        timestamp: DateTime.now().toUtc(),
        isFullscreen: true,
      ),
    );
  }

  /// Marks player as exiting fullscreen mode.
  void exitFullscreen() {
    if (_state.isDisposed || !_state.isFullscreen) return;
    _updateState(_state.copyWith(isFullscreen: false));
    _emitEvent(
      PlayerFullscreenChangedEvent(
        timestamp: DateTime.now().toUtc(),
        isFullscreen: false,
      ),
    );
  }

  /// Toggles fullscreen mode.
  void toggleFullscreen() {
    if (_state.isFullscreen) {
      exitFullscreen();
    } else {
      enterFullscreen();
    }
  }

  /// Reinitializes playback using the last [VideoSource] after a recoverable error.
  Future<void> retry() async {
    final source = _currentSource;
    if (_state.isDisposed || source == null) return;
    await initialize(source);
  }

  /// Internal helper used by [SponsorHubPlayer] surface widget.
  Widget buildVideoView(BuildContext context, {BoxFit fit = BoxFit.contain}) {
    final engine = _activeEngine;
    if (engine == null || _state.isDisposed) {
      return const SizedBox.shrink();
    }
    return engine.buildView(context, fit: fit);
  }

  VideoEngine? get _activeEngine => _engineController?.engine;

  void _onEngineSnapshot(int epoch, VideoEngineSnapshot snapshot) {
    if (_state.isDisposed || epoch != _initEpoch) return;

    if (snapshot.error != null) {
      _handleError(snapshot.error!);
      return;
    }

    var nextStatus = _state.status;
    if (snapshot.isCompleted) {
      nextStatus = PlayerStatus.completed;
    } else if (snapshot.isBuffering) {
      nextStatus = PlayerStatus.buffering;
    } else if (snapshot.isPlaying) {
      nextStatus = PlayerStatus.playing;
    } else if (snapshot.isInitialized &&
        (_state.status == PlayerStatus.initializing ||
            _state.status == PlayerStatus.playing ||
            _state.status == PlayerStatus.buffering)) {
      nextStatus = _state.status == PlayerStatus.initializing
          ? PlayerStatus.ready
          : PlayerStatus.paused;
    }

    final prevStatus = _state.status;
    final prevPosition = _state.position;

    _updateState(
      _state.copyWith(
        status: nextStatus,
        position: snapshot.position,
        duration: snapshot.duration,
        buffered: snapshot.bufferedPosition,
        aspectRatio: configuration.aspectRatio ?? snapshot.aspectRatio,
        clearError: true,
      ),
    );

    if (snapshot.position != prevPosition) {
      _emitEvent(
        PlayerPositionChangedEvent(
          timestamp: DateTime.now().toUtc(),
          position: snapshot.position,
          duration: snapshot.duration,
        ),
      );
    }

    if (nextStatus == PlayerStatus.completed &&
        prevStatus != PlayerStatus.completed) {
      _emitEvent(PlayerCompletedEvent(timestamp: DateTime.now().toUtc()));
    }
  }

  void _handleError(PlayerError error) {
    _updateState(_state.copyWith(status: PlayerStatus.error, error: error));
    _emitEvent(
      PlayerErrorEvent(timestamp: DateTime.now().toUtc(), error: error),
    );
  }

  void _updateState(SponsorHubPlayerState next) {
    if (_state.isDisposed) return;
    final prev = _state;
    _state = next;
    notifyListeners();

    if (prev.status != next.status) {
      _emitEvent(
        PlayerStateChangedEvent(
          timestamp: DateTime.now().toUtc(),
          previous: prev.status,
          current: next.status,
        ),
      );
    }
  }

  void _emitEvent(PlayerEvent event) {
    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  Future<void> _disposeEngineOnly({bool disposeInjected = false}) async {
    final existing = _engineController;
    _engineController = null;
    if (existing != null) {
      if (existing.engine == _injectedEngine && !disposeInjected) {
        return;
      }
      await existing.dispose();
    }
  }

  @override
  void dispose() {
    if (_state.isDisposed) return;
    _initEpoch++;
    _state = _state.copyWith(status: PlayerStatus.disposed);
    unawaited(_disposeEngineOnly(disposeInjected: true));
    unawaited(_eventController.close());
    super.dispose();
  }
}
