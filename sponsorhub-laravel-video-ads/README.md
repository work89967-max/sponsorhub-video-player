# SponsorHub Laravel Video Ads (`sponsorhub/laravel-video-ads`)

Reusable Laravel package providing a YouTube-style Web Video Player Blade component (`<x-sponsorhub-video-player />`) and a complete server-driven Video Advertisement backend with local WEBM/MP4 HTTP Range streaming, HS256 session tokens, 3-tier policy resolution, and playback-integrity event tracking.

## Features

- **Reusable YouTube-Style Blade Player:** `<x-sponsorhub-video-player />` with keyboard shortcuts, frosted-glass Settings popover (Sleep timer, Playback speed, Subtitles/CC, Ambient mode, Loop video, Quality), Autoplay toggle, and responsive fullscreen.
- **All 10 Core Ad Formats:** Pre-roll, Mid-roll, Post-roll, L-Shape (dual vertical + bottom creative), Fullscreen, Corner Logo, Bottom Sliding Ticker, Overlay/Banner, Companion, Rewarded/Interactive, and Sandboxed HTML ads.
- **Local Server Media Streaming:** Signed expiring URLs (`/api/v1/ads/media/{creative_uuid}`) with `WEBM` & `MP4` support, HTTP `200`/`206`/`416` Range requests, ETag caching, and optional Nginx `X-Accel-Redirect` / Apache `X-Sendfile`.
- **Admin REST APIs:** Campaign, Creative, Policy (timers, skip-after, mid-roll intervals, max ads, frequency caps), and Placement management protected by `AdAuthorizationContract`.
- **Security & Concurrency:** Short-lived HS256 JWT session tokens, signed `manifest_token` with per-slot `slot_id`, atomic frequency-cap and impression-budget enforcement, and server-authoritative rewarded playback validation.

## Installation

```bash
composer require sponsorhub/laravel-video-ads
php artisan vendor:publish --tag=video-ads-config
php artisan migrate
```

## Quick Usage (Blade Player Component)

```blade
<x-sponsorhub-video-player
    src="/videos/sample.mp4"
    client-id="your_client_id"
    video-id="video_123"
    viewer-id="viewer_456"
    companion-target="#companionSlot"
    :subtitles-available="true"
/>
```

Standalone player without ads:

```blade
<x-sponsorhub-video-player
    src="/videos/sample.mp4"
    :ads-enabled="false"
/>
```

## Testing

```bash
./vendor/bin/pest
./vendor/bin/pint --test
```

## License

MIT