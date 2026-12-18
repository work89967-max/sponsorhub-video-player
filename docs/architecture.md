# System Architecture — SponsorHub Video Player & Advertisement SDK (Revised)

## 1. Overview & Design Philosophy

The **SponsorHub Video Player & Advertisement SDK** consists of two **completely independent, reusable, publishable packages**:

1. **`sponsorhub-laravel-video-ads`** (Composer package: `sponsorhub/laravel-video-ads`) — Manages ad campaigns, creatives, scheduling policies, local media storage/streaming, tracking events, and exposes versioned REST APIs (`/api/v1/ads/*`) plus PHP integration contracts for the existing SponsorHub Admin Panel.
2. **`sponsorhub-flutter-video-player`** (Pub package: `sponsorhub_video_player`) — Provides a YouTube-like video player UI, engine abstraction (`media_kit` / `video_player`), server-driven ad scheduler, all 10 ad format renderers, sandboxed HTML WebView, and reliable event tracking.

### Core Principle: Server Controls Policy, Client Renders Experience

- **Laravel** mints short-lived session tokens, evaluates frequency caps & policies, issues signed media URLs, and validates/deduplicates tracking events.
- **Flutter** holds **zero permanent secrets**, fetches a session token + ad manifest, monitors the playback timeline, renders the requested ad format, and reports tracking events.

---

## 2. System Architecture Diagram

```mermaid
flowchart TB
    subgraph Admin["Existing SponsorHub Admin Panel (Host App)"]
        A1["Campaign, Creative, Format, Timer & Policy UI"]
    end

    subgraph Laravel["sponsorhub-laravel-video-ads (Independent Laravel Package)"]
        L0["Integration Contracts & Admin REST APIs"]
        L1["Session Token Endpoint (/api/v1/ads/session)"]
        L2["Manifest & Tracking APIs (/api/v1/ads/manifest, /events)"]
        L3["ManifestBuilder & FrequencyCapService"]
        L4["TrackingService (Idempotency + Reward Dedupe)"]
        L5["MediaStreamService (HTTP 206 / X-Accel-Redirect)"]
        L6[("Database: 7 sh_ads_* Tables")]
        L7[("Local Disk: storage/app/sponsorhub-ads")]
    end

    subgraph Flutter["sponsorhub-flutter-video-player (Independent Flutter SDK)"]
        F1["SponsorHubVideoPlayer Widget"]
        F2["PlayerEngine (media_kit / video_player)"]
        F3["AdScheduler (Pre/Mid/Post + Overlays)"]
        F4["Format Renderers + Sandboxed WebView"]
        F5["Session & Tracking Queue Client"]
    end

    Admin -->|"Contracts or Admin APIs"| L0 --> L6
    F5 -->|"1. Request Session Token (Public Client ID)"| L1
    F3 <-->|"2. Fetch Manifest (Bearer Session Token)"| L2
    F2 <-->|"3. Stream Video (Signed URL + HTTP 206 Range)"| L5
    F4 <-->|"4. Load Image/HTML (Signed URL)"| L5
    F5 -->|"5. Batch Events (Session + Manifest Token + event_uuid)"| L2
    L2 --> L3 --> L6
    L2 --> L4 --> L6
    L5 --> L7
```

---

## 3. Laravel Package Architecture & Admin Integration

> **No Separate Admin Dashboard:**
> `sponsorhub-laravel-video-ads` does **not** ship a duplicate Blade/Inertia/React Admin Dashboard. The existing **SponsorHub Admin Panel** manages all campaigns, creatives, ad formats, timers, and frequency policies using our reusable Admin APIs and PHP Contracts.

### 3.1 Independent Package Structure
```text
sponsorhub-laravel-video-ads/
├── composer.json                   # Independently installable & publishable
├── config/video-ads.php            # Disk, session TTL, server streaming driver, rate limits
├── database/migrations/            # 7 `sh_ads_*` tables
├── routes/api.php                  # /api/v1/ads/* (SDK + Admin routes)
├── src/
│   ├── VideoAdsServiceProvider.php
│   ├── Contracts/
│   │   ├── AdAuthorizationContract.php     # Host app plugs in admin role check
│   │   ├── SessionTokenContract.php        # Optional host Sanctum/JWT bridge
│   │   └── AdAnalyticsContract.php         # Query campaign stats directly in PHP
│   ├── Http/
│   │   ├── Controllers/Sdk/                # SessionController, ManifestController, TrackingController, MediaController
│   │   ├── Controllers/Admin/              # Campaign, Creative, Policy, Placement, Analytics CRUD
│   │   └── Middleware/                     # VerifySessionToken, VerifyHostAdmin
│   ├── Models/                             # 7 Eloquent models
│   ├── Services/                           # SessionTokenService, ManifestBuilder, FrequencyCapService, TrackingService, MediaStreamService
│   └── Events/                             # AdRewardGranted, CampaignBudgetExhausted
└── tests/                                  # Standalone Pest + Orchestra Testbench suite
```

---

## 4. Flutter Package Architecture (`sponsorhub-flutter-video-player`)

- **Independently Installable**: Pure Dart/Flutter package (`flutter pub add sponsorhub_video_player`) with zero coupling to the SponsorHub host app.
- **Pluggable Engine**: `PlayerEngine` interface with `MediaKitPlayerEngine` (primary, full WEBM) and `VideoPlayerEngine` (lightweight fallback).
- **Widget & Controller API**: Host apps embed `SponsorHubVideoPlayer(controller: ...)` and optionally `SponsorHubCompanionAdView(controller: ...)` with callbacks (`onRewardEarned`, `onAdEvent`, `onError`).

---

## 5. Local Video Storage & Production Streaming Requirements

1. **HTTP Range Support (`206 Partial Content` & `416`)**:
   - Parses `Range: bytes=start-end` headers.
   - Returns `206 Partial Content` with `Accept-Ranges: bytes`, `Content-Range`, `Content-Length`, and `ETag`.
   - Returns `416 Range Not Satisfiable` for invalid/out-of-bounds byte ranges.
2. **Memory-Safe Chunked Streaming**:
   - PHP fallback streams files in `64 KB` chunks (`fread` + `flush`) so `50 MB` videos never exceed PHP `memory_limit`.
3. **Production Server Compatibility (`X-Accel-Redirect` / `X-Sendfile`)**:
   - Configurable `streaming_driver` in `config/video-ads.php`:
     - `php` (default for local dev / Artisan / Herd)
     - `nginx` (validates signed URL in PHP, then delegates file transfer to Nginx via `X-Accel-Redirect`, freeing PHP-FPM workers immediately)
     - `apache` (delegates via `X-Sendfile`)
4. **MIME Types & Storage**:
   - Stored in `storage/app/sponsorhub-ads` (outside `public/`), accessible **only** via Laravel-signed streaming URLs.
   - Explicit MIME headers: `video/webm`, `video/mp4`, `image/png`, `image/jpeg`, `image/webp`, `text/html; charset=utf-8`.

### Required Nginx `internal;` Configuration (Production)
When `VIDEO_ADS_STREAMING_DRIVER=nginx` is enabled, configure the Nginx server block so `/_internal_ads/` is strictly internal and cannot be requested directly by clients:

```nginx
location /_internal_ads/ {
    internal;
    alias /var/www/sponsorhub/storage/app/sponsorhub-ads/;
}
```