# Changelog

## 0.1.0 - 2026-12-18

- Initial release of `sponsorhub_video_player`.
- Engine-agnostic `VideoEngine` abstraction with `MediaKitEngine` (WEBM + MP4) and `VideoPlayerEngine` adapters.
- `SponsorHubPlayerController` and responsive YouTube-like `SponsorHubPlayer` widget with fullscreen and background lifecycle handling.
- Server-driven advertisement engine (`SponsorHubAdController`, `AdScheduler`, `AdTrackingQueue`, `RewardCoordinator`).
- All 10 ad format renderers (`pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion`, `rewarded`) and `SandboxedHtmlAdView`.