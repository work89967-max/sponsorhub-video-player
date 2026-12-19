# Flutter Public API

## `VideoSource`
- `VideoSource.network(String url, {Map<String, String> headers})`
- `VideoSource.asset(String assetPath, {String? package})`
- `VideoSource.file(String filePath)` (throws `PlayerErrorCode.unsupportedPlatform` on Web)

## `SponsorHubPlayerConfiguration`
- `autoplay` (default `false`)
- `looping` (default `false`)
- `initialPosition` (default `Duration.zero`)
- `initialVolume` (`0.0..1.0`, default `1.0`)
- `initialPlaybackSpeed` (`> 0.0 && <= 4.0`, default `1.0`)
- `aspectRatio` (optional `> 0.0`)
- `showControls` (default `true`)
- `controlsAutoHide` (default `true`)
- `controlsAutoHideDuration` (default `3s`)
- `allowFullscreen`, `allowSeeking`, `allowVolumeControl`, `allowPlaybackSpeedControl` (default `true`)
- `pauseOnBackground` (default `true`), `resumeOnForeground` (default `false`)
- `engineType` (`VideoEngineType.auto | mediaKit | videoPlayer`)

## `SponsorHubPlayerController`
- `initialize(VideoSource)`, `play()`, `pause()`, `togglePlayPause()`, `seekTo(Duration)`
- `setVolume(double)`, `setPlaybackSpeed(double)`
- `enterFullscreen()`, `exitFullscreen()`, `toggleFullscreen()`
- `retry()`, `dispose()`
- `state` (`SponsorHubPlayerState`) & `events` (`Stream<PlayerEvent>`)