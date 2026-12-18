import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

class FakeVideoEngine implements VideoEngine {
  FakeVideoEngine({
    this.failOnInit = false,
    this.initError = const PlayerError(
      code: PlayerErrorCode.networkFailure,
      message: 'Simulated network failure',
    ),
    this.initialDuration = const Duration(minutes: 1),
    this.initialAspectRatio = 16 / 9,
  });

  bool failOnInit;
  PlayerError initError;
  final Duration initialDuration;
  final double initialAspectRatio;

  final StreamController<VideoEngineSnapshot> _controller =
      StreamController<VideoEngineSnapshot>.broadcast();

  VideoEngineSnapshot _snapshot = const VideoEngineSnapshot();
  bool disposed = false;
  int initializeCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  double lastVolume = 1.0;
  double lastSpeed = 1.0;

  @override
  Stream<VideoEngineSnapshot> get stateStream => _controller.stream;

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
    initializeCalls++;
    lastVolume = volume;
    lastSpeed = playbackSpeed;

    if (failOnInit) {
      _snapshot = _snapshot.copyWith(error: initError, isPlaying: false);
      if (!_controller.isClosed) _controller.add(_snapshot);
      throw initError;
    }

    _snapshot = VideoEngineSnapshot(
      isInitialized: true,
      duration: initialDuration,
      aspectRatio: initialAspectRatio,
    );
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Future<void> play() async {
    playCalls++;
    _snapshot = _snapshot.copyWith(isPlaying: true, isCompleted: false);
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    _snapshot = _snapshot.copyWith(isPlaying: false);
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Future<void> seekTo(Duration position) async {
    _snapshot = _snapshot.copyWith(position: position);
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    lastSpeed = speed;
  }

  void emitPosition(Duration position, {Duration? buffered}) {
    _snapshot = _snapshot.copyWith(
      position: position,
      bufferedPosition: buffered ?? _snapshot.bufferedPosition,
    );
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  void emitBuffering(bool buffering) {
    _snapshot = _snapshot.copyWith(isBuffering: buffering);
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  void emitCompleted() {
    _snapshot = _snapshot.copyWith(
      isPlaying: false,
      isCompleted: true,
      position: _snapshot.duration,
    );
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  void emitError(PlayerError error) {
    _snapshot = _snapshot.copyWith(error: error, isPlaying: false);
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Widget buildView(BuildContext context, {BoxFit fit = BoxFit.contain}) {
    return const SizedBox.expand(
      key: Key('fake_video_surface'),
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _controller.close();
  }
}
