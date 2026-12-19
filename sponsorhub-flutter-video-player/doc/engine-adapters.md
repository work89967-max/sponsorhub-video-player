# Engine Adapters & Platform Compatibility

## `VideoEngineType.auto` Resolution
- **Android / iOS / Desktop**: Resolves to `MediaKitEngine` (`media_kit`), enabling native WEBM (VP8/VP9/AV1) and MP4 playback.
- **Flutter Web**: Resolves to `VideoPlayerEngine` (`video_player` HTML5 `<video>`).

## Adapters
1. **`MediaKitEngine`**: Uses `media_kit` + `media_kit_video`. Host apps using `MediaKitEngine` should depend on `media_kit_libs_video` to bundle native `libmpv` binaries.
2. **`VideoPlayerEngine`**: Uses `video_player`. Lightweight, but iOS `AVPlayer` and Safari Web do not natively support `.webm` containers.

## Error Mapping
Both adapters map failures into `PlayerError`:
- `invalidSource`, `networkFailure`, `unsupportedFormat`, `engineInitializationFailure`, `playbackFailure`, `unsupportedPlatform`, `disposedControllerAccess`.