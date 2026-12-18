# API Specification — `sponsorhub-laravel-video-ads` (v1, Revised)

## 1. General Conventions

- **Base Path**: `/api/v1/ads`
- **Versioning**: URI-based (`/v1/`).
- **Authentication**:
  - **No permanent secret in Flutter SDK.**
  - Step 1: Client sends public `X-SH-Client-Id` to `POST /api/v1/ads/session` to receive a short-lived `session_token` (Bearer token, TTL 30m) signed exclusively by Laravel.
  - Step 2: Subsequent SDK calls (`/manifest`, `/events`) send `Authorization: Bearer <session_token>`.

---

## 2. SDK Endpoints (Flutter Client -> Laravel)

### 2.1 Create Short-Lived Session Token
- **Endpoint**: `POST /api/v1/ads/session`
- **Headers**: `X-SH-Client-Id: sh_app_mobile_v1`
- **Request Body**:
```json
{
  "viewer_id": "usr_4421_or_device_uuid",
  "device_fingerprint": "sha256_device_hash",
  "platform": "ios"
}
```
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "session_token": "eyJhbGciOiJIUzI1NiJ9...",
    "token_type": "Bearer",
    "expires_in": 1800,
    "expires_at": "2026-12-18T06:30:00Z"
  }
}
```

### 2.2 Fetch Ad Manifest
- **Endpoint**: `POST /api/v1/ads/manifest`
- **Headers**: `Authorization: Bearer <session_token>`
- **Request Body**:
```json
{
  "video_id": "vid_987654",
  "video_duration_seconds": 1200,
  "platform": "ios",
  "engine": "media_kit",
  "supported_codecs": ["vp9", "vp8", "h264"]
}
```
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "manifest_id": "man_01JFX9K2P8",
    "manifest_token": "server_signed_manifest_jwt...",
    "generated_at": "2026-12-18T06:00:00Z",
    "policy": {
      "preroll_enabled": true,
      "postroll_enabled": true,
      "midroll_interval_seconds": 300,
      "midroll_timestamps": [180, 600],
      "max_ads_per_video": 5,
      "skip_after_seconds": 5,
      "min_gap_seconds": 120,
      "banner_duration_seconds": 15,
      "fullscreen_duration_seconds": 10,
      "logo_visible": true,
      "bottom_text_repeat_seconds": 180
    },
    "ads": [
      {
        "slot_id": "slot_9f8a7b6c5d4e3f2a1b0c9d8e7f6a5b4c",
        "placement_id": 12,
        "campaign_uuid": "cmp_01JFX...",
        "creative_uuid": "crt_01JFX...",
        "ad_format": "pre_roll",
        "creative_type": "video",
        "media_url": "https://api.example.com/api/v1/ads/media/crt_01JFX...?variant=primary&expires=1797577200&sig=abc",
        "mime_type": "video/webm",
        "fallback_media_url": "https://api.example.com/api/v1/ads/media/crt_01JFX...?variant=fallback&expires=1797577200&sig=def",
        "fallback_mime_type": "video/mp4",
        "duration_seconds": 15,
        "skip_after_seconds": 5,
        "click_url": "https://sponsor.example.com/promo",
        "trigger_at_seconds": 0,
        "reward_opportunity_id": null,
        "metadata": {}
      }
    ]
  }
}
```

### 2.3 Track Ad Events (Idempotent + Playback-Integrity Validated)
- **Endpoint**: `POST /api/v1/ads/events`
- **Headers**: `Authorization: Bearer <session_token>`
- **Supported `event_type` values**: `impression`, `progress`, `click`, `complete`, `skip`, `reward_granted`, `error`
- **Request Body**:
```json
{
  "manifest_token": "server_signed_manifest_jwt...",
  "events": [
    {
      "event_uuid": "550e8400-e29b-41d4-a716-446655440000",
      "slot_id": "slot_9f8a7b6c5d4e3f2a1b0c9d8e7f6a5b4c",
      "placement_id": 12,
      "campaign_uuid": "cmp_01JFX...",
      "creative_uuid": "crt_01JFX...",
      "video_id": "vid_987654",
      "event_type": "progress",
      "playback_position_seconds": 10,
      "reward_opportunity_id": "rew_01JFX...",
      "occurred_at": "2026-12-18T06:01:22Z",
      "metadata": { "ad_format": "rewarded" }
    }
  ]
}
```
- **Server Validation**:
  - `placement_id`, `creative_uuid`, and `campaign_uuid` must match an entry inside `manifest_token`.
  - For `progress` (rewarded playback heartbeats): requires prior `impression`, monotonic `playback_position_seconds > last_verified_position`, and `(new_position - last_verified_position) <= (server_now - last_server_at) + 2s` (rejects impossible speed/rapid completion and replayed/out-of-order progress).
  - For `reward_granted`: `reward_opportunity_id` must match `manifest_token`, server-tracked progress must reach completion criteria (`last_verified_position >= duration_seconds - 1` and `server_now - impression.created_at >= duration_seconds - 1`; client `occurred_at` is ignored for eligibility), and `dedupe_key` must be unique.
- **Response (`200 OK`)**:
```json
{
  "success": true,
  "data": {
    "accepted": 1,
    "duplicates_ignored": 0,
    "rejected": 0
  }
}
```

### 2.4 Stream Ad Media (HTTP Range Supported)
- **Endpoint**: `GET /api/v1/ads/media/{creative_uuid}?variant={primary|fallback}&expires={ts}&sig={hmac}`
- **Responses**:
  - `206 Partial Content` when `Range: bytes=start-end` is valid (`Accept-Ranges: bytes`, `Content-Range`, `Content-Length`, `ETag`).
  - `200 OK` when no `Range` header is sent.
  - `416 Range Not Satisfiable` when byte range is out of bounds.
  - `403 Forbidden` when `sig` is invalid or `expires` has passed.

---

## 3. Admin Endpoints (For Existing SponsorHub Admin Panel)

Protected by host `auth:sanctum` + `AdAuthorizationContract::canManageAds($user)`.

| Method | Endpoint | Purpose |
| --- | --- | --- |
| `GET/POST/PUT/DELETE` | `/api/v1/ads/admin/campaigns` | Manage campaigns, dates, priority & impression budgets |
| `GET/POST/PUT/DELETE` | `/api/v1/ads/admin/creatives` | Upload primary/fallback files, HTML, ticker text & metadata |
| `GET/POST/PUT/DELETE` | `/api/v1/ads/admin/placements` | Assign creatives to slots, timestamps & weights |
| `GET/PUT` | `/api/v1/ads/admin/policies` | Configure global (`scope_key=global`), campaign, or video-specific policies |
| `GET` | `/api/v1/ads/admin/analytics/summary` | Impressions, clicks, CTR, skips, completions & rewards |