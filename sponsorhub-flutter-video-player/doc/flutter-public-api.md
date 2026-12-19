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
## YouTube-Style Player Controls & Dual-Creative L-Shape Ads

SponsorHubPlayer supports optional host hooks for adaptive quality, captions, and Picture-in-Picture alongside built-in playback speed, seek -10s/+10s, volume slider, remaining-time toggle, and keyboard shortcuts (Space/K, J/L, ArrowLeft/ArrowRight, M, F):

- vailableQualities, selectedQuality, onQualitySelected
- subtitlesAvailable, subtitlesEnabled, onToggleSubtitles
- onTogglePictureInPicture

### L-Shape Ad Manifest Contract

Server-issued l_shape slots support separate vertical (media_url / html_content) and horizontal bottom (ottom_media_url / metadata.bottom_html_content / metadata.bottom_ticker_text) creatives, configurable side (left/ight), side_bar_width_ratio, ottom_bar_height_ratio, and server-controlled llow_close.