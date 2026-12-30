# SponsorHub Laravel Video Ads (`sponsorhub/laravel-video-ads`)

A reusable **Laravel Video Player & Self-Hosted Advertisement Server** that works across **unlimited videos** on your website and mobile apps (Flutter) — without relying on third-party ad networks.

Use one player component for 1 video or 100,000 videos: just pass a dynamic `src` and `video-id` for each video.

---

## Why Use This Package?

- **One Player for All Videos:** Drop `<x-swiftvideo-player />` (or `<x-sponsorhub-video-player />`) into any Blade template with dynamic `src` and `video-id`.
- **Self-Hosted Ad Server:** Manage your own sponsor campaigns, creatives, policies, placements, and analytics directly inside Laravel.
- **All 10 Ad Formats:** `pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion`, and `rewarded`.
- **Add Ads From Anywhere via API:** Push ads from an external admin panel, server, or Postman using `X-API-Key` — supporting **both file uploads and external media URLs** (`media_url`, `fallback_media_url`, `bottom_media_url`).
- **One Backend for Web & Mobile:** The exact same Laravel API powers both the Blade web player and the [`sponsorhub_video_player`](https://pub.dev/packages/sponsorhub_video_player) Flutter SDK.
- **Built-in Security & Integrity:** Short-lived HS256 JWT session tokens, signed media streaming URLs (`WEBM` & `MP4` with HTTP `200`/`206`/`416` Range requests), atomic frequency caps, and server-authoritative reward validation.

---

## Quick Start (3 Steps)

### Step 1: Install & Migrate

```bash
composer require sponsorhub/laravel-video-ads
php artisan vendor:publish --tag=video-ads-config
php artisan migrate
```

### Step 2: Set Your Admin API Key (`.env`)

This lets you add/manage ads from any external dashboard, server, or Postman using the `X-API-Key` header:

```env
VIDEO_ADS_ADMIN_API_KEY=your_strong_secret_key
```

> **Note:** Existing user-based auth (`AdAuthorizationContract`) continues to work as before. See [`docs/admin-integration-guide.md`](docs/admin-integration-guide.md) if you want role-based admin access.

### Step 2.5: Create a `client-id` (Required for Ads)

Run this once in `php artisan tinker` to register your website or Flutter app:

```bash
php artisan tinker
```

```php
\SponsorHub\VideoAds\Models\ApiClient::create([
    'client_id' => 'my_app_client',
    'name' => 'My Website / Flutter App',
    'is_active' => true,
]);
```

Use `my_app_client` as the `client-id` in your Blade player and Flutter app.

### Step 3: Add the Player to Your Blade View

**With ads enabled:**

```blade
<x-swiftvideo-player
    :src="$video->url"
    :video-id="$video->id"
    :viewer-id="auth()->id() ?? 'guest'"
    client-id="your_client_id"
    companion-target="#companionSlot"
    :subtitles-available="true"
/>

<div id="companionSlot"></div>
```

*(The alias `<x-sponsorhub-video-player />` also works and is 100% identical.)*

**Standalone player (no ads):**

```blade
<x-swiftvideo-player
    src="/videos/sample.mp4"
    :ads-enabled="false"
/>
```

**Using on multiple videos (e.g., a video list or detail page):**

```blade
@foreach($videos as $video)
    <x-swiftvideo-player
        :src="$video->url"
        :video-id="'vid_' . $video->id"
        :viewer-id="auth()->id() ?? 'guest'"
        client-id="your_client_id"
    />
@endforeach
```

---

## Add Ads via External API

All Admin API routes live under `/api/v1/ads/admin` and accept:

```http
Accept: application/json
X-API-Key: your_strong_secret_key
```

### Admin Endpoints

| Action | Method | Endpoint |
|---|---|---|
| List / Create Campaign | `GET` / `POST` | `/api/v1/ads/admin/campaigns` |
| Show / Update / Delete Campaign | `GET` / `PUT` / `DELETE` | `/api/v1/ads/admin/campaigns/{uuid}` |
| List / Create Creative (Ad) | `GET` / `POST` | `/api/v1/ads/admin/creatives` |
| Show / Update / Delete Creative | `GET` / `PUT` / `DELETE` | `/api/v1/ads/admin/creatives/{uuid}` |
| Get / Upsert Policy | `GET` / `PUT` | `/api/v1/ads/admin/policies` |
| List / Create Placement | `GET` / `POST` | `/api/v1/ads/admin/placements` |
| Update / Delete Placement | `PUT` / `DELETE` | `/api/v1/ads/admin/placements/{id}` |
| Analytics Summary | `GET` | `/api/v1/ads/admin/analytics/summary` |

### 1. Create a Campaign

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/campaigns \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key" \
  -d '{
    "title": "Winter Sponsor Campaign",
    "status": "active",
    "priority": 20,
    "starts_at": "2026-12-01T00:00:00Z",
    "ends_at": "2027-01-31T23:59:59Z",
    "total_budget_impressions": 50000
  }'
```

Save `data.uuid` as `CAMPAIGN_UUID`.

### 2. Create a Creative (All 10 Formats Supported)

Supported `ad_format` values:
`pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion`, `rewarded`

Supported `creative_type` values: `video`, `image`, `html`, `text`

**Video ad using external URL (+ optional fallback):**

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "pre_roll",
    "creative_type": "video",
    "media_url": "https://cdn.example.com/ads/preroll.webm",
    "fallback_media_url": "https://cdn.example.com/ads/preroll.mp4",
    "click_url": "https://example.com/offer",
    "duration_seconds": 15
  }'
```

**L-Shape ad (vertical + bottom creatives):**

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/creatives \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "ad_format": "l_shape",
    "creative_type": "image",
    "media_url": "https://cdn.example.com/ads/vertical.png",
    "bottom_media_url": "https://cdn.example.com/ads/bottom.png",
    "click_url": "https://example.com/offer",
    "duration_seconds": 15
  }'
```

**Bottom Ticker text ad:**

```json
{
  "campaign_uuid": "CAMPAIGN_UUID",
  "ad_format": "bottom_ticker",
  "creative_type": "text",
  "ticker_text": "Special Offer: 50% Discount Today!",
  "click_url": "https://example.com/deal",
  "duration_seconds": 20
}
```

**HTML ad:** Set `"creative_type": "html"` and pass `"html_content": "<div>...</div>"`.  
**File upload instead of URL:** Send `multipart/form-data` with `file` (and optional `fallback_file`).

### 3. Create a Placement

```bash
curl -X POST https://your-domain.com/api/v1/ads/admin/placements \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key" \
  -d '{
    "campaign_uuid": "CAMPAIGN_UUID",
    "creative_uuid": "CREATIVE_UUID",
    "placement_type": "pre_roll",
    "trigger_at_seconds": 0
  }'
```

Supported `placement_type` values: `pre_roll`, `mid_roll`, `post_roll`, `overlay`, `companion`.

### 4. Set Ad Rules / Policy (Optional)

```bash
curl -X PUT https://your-domain.com/api/v1/ads/admin/policies \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -H "X-API-Key: your_strong_secret_key" \
  -d '{
    "preroll_enabled": true,
    "postroll_enabled": true,
    "midroll_interval_seconds": 180,
    "max_ads_per_video": 5,
    "skip_after_seconds": 5,
    "min_gap_seconds": 120,
    "frequency_cap_count": 3,
    "frequency_cap_window_hours": 24
  }'
```

---

## SDK API Endpoints (Called Automatically by Players)

Both the Web Blade player and Flutter SDK automatically call these endpoints:

| Purpose | Method | Endpoint | Auth |
|---|---|---|---|
| Create session token | `POST` | `/api/v1/ads/session` | `X-SH-Client-Id` |
| Fetch ad manifest | `POST` | `/api/v1/ads/manifest` | `Bearer {session_token}` |
| Stream local ad media | `GET` | `/api/v1/ads/media/{creative_uuid}` | Signed URL |
| Submit tracking events | `POST` | `/api/v1/ads/events` | `Bearer {session_token}` |

---

## Testing

```bash
./vendor/bin/pest
./vendor/bin/pint --test
```

## License

MIT