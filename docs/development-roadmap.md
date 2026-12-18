# Development Roadmap (Revised)

## Overview

Development is divided into **6 incremental phases**. Both packages (`sponsorhub/laravel-video-ads` and `sponsorhub_video_player`) are built to be **independently installable, configurable, testable, and publishable**, with **no separate Admin Dashboard** (the existing SponsorHub Admin Panel integrates via reusable APIs and PHP contracts).

> **Repository Plan (Post-Approval)**:
> When approved for implementation, two independent repositories will be created under `https://github.com/work89967-max`:
> 1. `sponsorhub-laravel-video-ads`
> 2. `sponsorhub-flutter-video-player`

---

## Phase Dependency Diagram

```mermaid
flowchart LR
    P1["Phase 1: Laravel Core, 7 Tables & Contracts"] --> P2["Phase 2: Session Auth, Range Streaming & Admin APIs"]
    P2 --> P3["Phase 3: Policy Engine, Manifest & Atomic Tracking"]
    P1 --> P4["Phase 4: Flutter Core Player, Engine Adapters & UI"]
    P3 --> P5["Phase 5: Flutter Ad Scheduler, All Formats & Fallback"]
    P4 --> P5
    P5 --> P6["Phase 6: Cross-Platform QA & Package Publishing Prep"]
```

---

## Phase 1: Laravel Package Foundation, Schema & Admin Contracts
- **Dependencies**: Architecture approval.
- **Deliverables**:
  - `composer.json`, `VideoAdsServiceProvider`, publishable `config/video-ads.php`.
  - Migrations for all 7 `sh_ads_*` tables with full indexes, unique constraints (`event_uuid`, `dedupe_key`), and `ON DELETE` foreign keys.
  - Integration contracts (`AdAuthorizationContract`, `SessionTokenContract`, `AdAnalyticsContract`) for the existing SponsorHub Admin Panel.
- **Exit Criteria**: Pest + Orchestra Testbench passes all schema & model relationship tests independently.

## Phase 2: Short-Lived Session Auth, Streaming & Admin APIs
- **Dependencies**: Phase 1.
- **Deliverables**:
  - `SessionTokenService` & `POST /api/v1/ads/session` (zero permanent secrets on client).
  - `MediaStreamService` with `206 Partial Content`, `416 Range Not Satisfiable`, `ETag`, chunked PHP stream, and `X-Accel-Redirect` (Nginx) / `X-Sendfile` (Apache) support.
  - Signed media URLs (server-only secret) + magic-byte upload validation.
  - Reusable Admin REST APIs (`/api/v1/ads/admin/*`) for campaigns, creatives (primary + MP4 fallback), placements, policies, and analytics.
- **Exit Criteria**: Feature tests verify session TTL/revocation, `206`/`416` streaming, and admin CRUD.

## Phase 3: Policy Engine, Manifest Builder & Atomic Tracking
- **Dependencies**: Phase 2.
- **Deliverables**:
  - 3-tier policy resolution (`video` -> `campaign` -> `global`).
  - `ManifestBuilder` (`POST /api/v1/ads/manifest`) issuing server-signed `manifest_token`.
  - `FrequencyCapService` (`FOR UPDATE` row locking) and atomic `delivered_impressions` budget updates.
  - `TrackingService` (`POST /api/v1/ads/events`) with `event_uuid` idempotency and `dedupe_key` reward anti-cheat.
- **Exit Criteria**: Concurrency & double-count tests pass; contract JSON fixtures verified.

## Phase 4: Flutter Core Player, Engine Adapters & YouTube UI
- **Dependencies**: Phase 1 (runs in parallel with Phases 2–3).
- **Deliverables**:
  - Standalone `sponsorhub_video_player` package (`pubspec.yaml`, public exports, config).
  - `PlayerEngine` abstraction + `MediaKitPlayerEngine` (Android/iOS WEBM) + `VideoPlayerEngine` (lightweight/Web fallback).
  - YouTube-like UI (`SponsorHubVideoPlayer`): play/pause, seek bar, duration, fullscreen, loading & error retry states.
- **Exit Criteria**: Widget tests pass; standalone example app plays local-server `.webm` and `.mp4` videos.

## Phase 5: Flutter Ad Scheduler, All 10 Formats & Tracking Queue
- **Dependencies**: Phase 3 & Phase 4.
- **Deliverables**:
  - `SessionClient` & `TrackingClient` (auto-refreshes short-lived `session_token`, attaches `manifest_token`, retries with `event_uuid`).
  - `AdScheduler` (pre/mid/post-roll, intervals, timestamps, `min_gap_seconds`, `max_ads_per_video`, seek/pause/buffering, linear-over-overlay priority).
  - Codec fallback logic (`fallback_media_url` proactive & runtime switching).
  - All 10 format renderers + `SponsorHubCompanionAdView` + sandboxed `HtmlWebViewRenderer`.
- **Exit Criteria**: `AdScheduler`, `CodecFallback`, and all renderer widget tests pass.

## Phase 6: Cross-Platform QA & Package Publishing Readiness
- **Dependencies**: Phase 5.
- **Deliverables**:
  - Cross-platform integration tests on Android, iOS, and Flutter Web (Chrome & Safari).
  - WebView sandbox security verification (`file://` & `intent://` blocked).
  - `composer validate` & `dart pub publish --dry-run` clean passes + integration guide for the SponsorHub Admin Panel.
- **Exit Criteria**: Full independent test suites green; ready for repo creation under `https://github.com/work89967-max` upon approval.