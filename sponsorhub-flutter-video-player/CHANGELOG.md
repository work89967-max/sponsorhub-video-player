# Changelog

## 0.1.2 - 2026-12-30

- Improved `README.md` with clear quick-start examples for standalone and API-driven ad playback across unlimited videos.
- Documented all 10 supported ad formats and Laravel backend API integration.

## 0.1.1 - 2026-12-19

- Added seek preview tooltip while dragging the progress bar.
- Added double-tap left and right seeking (-10s / +10s).
- Added visual feedback for double-tap seeking.
- Improved video player control interactions.

## 0.1.0 - 2026-12-18

- Initial release of `sponsorhub_video_player`.
- Engine-agnostic `VideoEngine` abstraction with `MediaKitEngine` (WEBM + MP4) and `VideoPlayerEngine` adapters.
- `SponsorHubPlayerController` and responsive YouTube-like `SponsorHubPlayer` widget with fullscreen and background lifecycle handling.
- Server-driven advertisement engine (`SponsorHubAdController`, `AdScheduler`, `AdTrackingQueue`, `RewardCoordinator`).
- All 10 ad format renderers (`pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion`, `rewarded`) and `SandboxedHtmlAdView`.
