import 'package:flutter/widgets.dart';

import '../core/video_source.dart';
import 'video_engine_state.dart';

/// Engine-independent playback contract implemented by all video adapters.
abstract interface class VideoEngine {
  Future<void> initialize(
    VideoSource source, {
    bool looping = false,
    double volume = 1.0,
    double playbackSpeed = 1.0,
  });

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  Future<void> setVolume(double volume);

  Future<void> setPlaybackSpeed(double speed);

  Future<void> dispose();

  Duration get currentPosition;

  Duration get duration;

  Duration get bufferedPosition;

  bool get isPlaying;

  bool get isBuffering;

  double? get aspectRatio;

  Stream<VideoEngineSnapshot> get stateStream;

  Widget buildView(BuildContext context, {BoxFit fit = BoxFit.contain});
}
