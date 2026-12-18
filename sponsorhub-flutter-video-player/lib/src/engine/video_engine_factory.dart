import 'package:flutter/foundation.dart';

import 'adapters/media_kit_engine.dart';
import 'adapters/video_player_engine.dart';
import 'video_engine.dart';

/// Engine selection strategy for [SponsorHubPlayerConfiguration].
enum VideoEngineType {
  /// Automatically selects [MediaKitEngine] on native platforms (for WEBM + MP4)
  /// and [VideoPlayerEngine] on Web.
  auto,
  mediaKit,
  videoPlayer,
}

typedef VideoEngineBuilder = VideoEngine Function();

/// Creates [VideoEngine] instances without coupling UI or controller to a concrete adapter.
class VideoEngineFactory {
  const VideoEngineFactory({
    VideoEngineBuilder? mediaKitBuilder,
    VideoEngineBuilder? videoPlayerBuilder,
  })  : _mediaKitBuilder = mediaKitBuilder,
        _videoPlayerBuilder = videoPlayerBuilder;

  final VideoEngineBuilder? _mediaKitBuilder;
  final VideoEngineBuilder? _videoPlayerBuilder;

  VideoEngine create(VideoEngineType type) {
    final resolved = resolveType(type);
    return switch (resolved) {
      VideoEngineType.mediaKit => (_mediaKitBuilder ?? MediaKitEngine.new)(),
      VideoEngineType.videoPlayer =>
        (_videoPlayerBuilder ?? VideoPlayerEngine.new)(),
      VideoEngineType.auto => (_videoPlayerBuilder ?? VideoPlayerEngine.new)(),
    };
  }

  static VideoEngineType resolveType(VideoEngineType requested) {
    if (requested != VideoEngineType.auto) {
      return requested;
    }
    if (kIsWeb) {
      return VideoEngineType.videoPlayer;
    }
    return VideoEngineType.mediaKit;
  }
}
