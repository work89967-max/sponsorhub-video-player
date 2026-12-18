# Player & Advertisement Architecture (`sponsorhub_video_player`)

## Layers

1. **Core Player (`lib/src/core/`, `lib/src/engine/`, `lib/src/lifecycle/`)**: Engine-independent playback (`SponsorHubPlayerController`, `VideoEngine`, `MediaKitEngine`, `VideoPlayerEngine`).
2. **Ad API & Session (`lib/src/ads/api/`, `auth/`, `manifest/`)**: `AdApiClient`, `AdSessionManager` (short-lived Bearer tokens), and `AdManifestRepository` (401 auto-refresh).
3. **Timeline & Scheduler (`lib/src/ads/timeline/`, `scheduler/`)**: `AdTimeline` and `AdScheduler` enforce `minGapSeconds`, `maxAdsPerVideo`, forward/backward seek rules, natural post-roll detection, and L-shape-over-banner priority.
4. **Tracking & Reward (`lib/src/ads/tracking/`, `reward/`)**: `AdTrackingQueue` preserves `event_uuid` and `slot_id` with bounded retries; `RewardCoordinator` requires server confirmation before granting `RewardStatus.granted`.
5. **Renderers & Widgets (`lib/src/ads/renderers/`, `widgets/`)**: `LinearAdOverlay`, `LShapeAdOverlay`, `CornerLogoOverlay`, `BottomTickerOverlay`, `OverlayBannerView`, `SponsorHubCompanionAdView`, and `SandboxedHtmlAdView`.

## HTML Security & Platform Notes
- `SandboxedHtmlAdView` disables JavaScript by default (`allowHtmlJavaScript: false`), registers zero `JavaScriptChannel`s, and blocks `file://`, `intent://`, `tel:`, `sms:` navigation.
- On Web or desktop environments without `webview_flutter` platform implementations, `SandboxedHtmlAdView` renders a safe non-executing fallback box.