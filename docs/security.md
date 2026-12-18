# Security & Tracking Architecture (Revised)

## 1. Zero-Secret Client Authentication Flow

> **Why we changed this (Beginner-Friendly Explanation):**
> Never put a permanent secret password or signing key inside a mobile app (Flutter) or web frontend. Anyone can decompile an APK/IPA or inspect browser JavaScript and steal that secret. Instead, the Flutter SDK only knows a **public Client ID** and asks the Laravel server for a **short-lived Session Token** before playing videos.

### 1.1 Authentication Flow Diagram

```mermaid
sequenceDiagram
    participant App as Flutter App / SDK
    participant Auth as Laravel Auth Endpoint (/api/v1/ads/session)
    participant API as Laravel Ad & Tracking APIs
    participant Media as Laravel Media Stream

    App->>Auth: POST /api/v1/ads/session (X-SH-Client-Id, viewer_id, device_fingerprint, optional Host Bearer Token)
    Note over Auth: Validates Client ID, Origin/Bundle ID, Rate Limit.<br/>Mints short-lived token (TTL: 30m) signed with SERVER-ONLY key.
    Auth-->>App: { session_token, expires_at }

    App->>API: POST /api/v1/ads/manifest (Authorization: Bearer session_token)
    Note over API: Verifies server-signed session_token & viewer_id.<br/>Generates manifest_token (with placement_ids + reward_opportunity_id) & signed media_urls.
    API-->>App: AdManifest (manifest_token, ads[], signed media_urls)

    App->>Media: GET /api/v1/ads/media/{uuid}?expires=...&sig=... (Range: bytes=0-...)
    Media-->>App: 206 Partial Content

    App->>API: POST /api/v1/ads/events (impression -> progress heartbeats -> reward_granted)
    Note over API: Validates session_token + manifest_token + placement_id + monotonic progress.<br/>Grants reward only when server-tracked playback criteria are met.
```

### 1.2 Session Token Design
- **Issued By**: `POST /api/v1/ads/session` (or via host app `SessionTokenContract` if the user is already authenticated with Sanctum/JWT).
- **Signing**: Signed exclusively on the server using Laravel's server-side key (`APP_KEY` or `VIDEO_ADS_SERVER_SECRET` via HMAC-SHA256 / JWT). The Flutter SDK **never** possesses any signing key.
- **Claims**: `jti` (unique token ID for revocation), `client_id`, `viewer_id`, `device_hash`, `iat`, `exp` (default TTL: **30 minutes**).
- **Revocation**: Checked against Laravel Cache/Redis blacklist on sensitive endpoints (`reward_granted`).

### 1.3 Admin Endpoints (`/api/v1/ads/admin/*`)
- Protected by the host SponsorHub application's auth middleware (default: `auth:sanctum`) and `AdAuthorizationContract::canManageAds($user)`.
- No separate admin login system is created.

---

## 2. Replay Protection & Playback-Integrity Validation (Rewarded Ads)

> **Important Trust Boundary:**
> Client telemetry **cannot cryptographically prove human attention** (a user or modified client can play a video without looking at the screen). These controls provide **playback-integrity validation**—ensuring ads cannot be skipped, fast-forwarded, forged, or double-claimed—rather than proof that a human watched the ad.

1. **Manifest Token Binding (`placement_id` + `reward_opportunity_id`)**:
   - Every `/manifest` response includes a server-signed `manifest_token` containing `(manifest_id, viewer_id, video_id, issued_placements[{placement_id, creative_uuid, campaign_uuid, reward_opportunity_id}], exp)`.
   - Every tracking event must include `placement_id` and is validated against `manifest_token`.
2. **Idempotency (`event_uuid`)**:
   - Every event carries a client-generated UUIDv4 (`event_uuid`) with a `UNIQUE` database constraint on `sh_ads_tracking_events.event_uuid`.
   - Retried requests are safely ignored (`duplicates_ignored`), never incrementing frequency caps or campaign budgets.
3. **Server-Tracked Rewarded Playback Progress**:
   - For `rewarded` ads, the Flutter SDK emits periodic `progress` (heartbeat) events (e.g., every 5 seconds of active playback) carrying `reward_opportunity_id` and `playback_position_seconds`.
   - Client-provided `occurred_at` is stored for analytics only and is **never** trusted for reward eligibility.
   - Laravel maintains server-side progress state per `reward_opportunity_id` (using **server `created_at` / `now()`** timestamps) and enforces:
     1. **Impression Prerequisite**: `progress` and `reward_granted` are rejected if no prior `impression` exists for that `reward_opportunity_id`.
     2. **Monotonic Order (No Out-of-Order / Replayed Progress)**: Each `progress` event must satisfy `new_position > last_verified_position` and `0 <= new_position <= duration_seconds + 2`. Backward or duplicate positions are rejected.
     3. **Impossible Progress / Rapid Completion Check**: The position advance between two server-received events cannot exceed actual elapsed server time plus network jitter tolerance:
        `(new_position - last_verified_position) <= (server_now - last_server_at) + 2s`.
        Jumping from `0s` to `30s` in 2 seconds of server time is rejected as rapid/forged completion.
     4. **Required Completion Criteria**: `reward_granted` is accepted **only** when the server-side reward opportunity reaches:
        - `last_verified_position >= duration_seconds - 1` (or `>= 95%` of `duration_seconds`), AND
        - Total server-elapsed time since `impression.created_at` is `>= duration_seconds - 1`.
     5. **Unique Reward Deduplication**: `dedupe_key = SHA256(reward_opportunity_id + ':' + viewer_id)` has a `UNIQUE` constraint in `sh_ads_tracking_events`, blocking replay or double claims even with a new `event_uuid`.
4. **Rate Limiting & Privacy**:
   - `/session`: `20 req/min` per IP + `device_hash`.
   - `/manifest`: `60 req/min` per `viewer_id` + IP.
   - `/events`: `120 req/min` per `viewer_id` + IP.
   - Raw IPs and User-Agents are never stored; only keyed SHA-256 hashes (`ip_hash`, `user_agent_hash`).

---

## 3. Signed Media Streaming URLs

- Creatives are stored outside `public/` (`storage/app/sponsorhub-ads/`).
- Laravel generates signed streaming URLs using its **server-only key**:
  `/api/v1/ads/media/{creative_uuid}?variant={primary|fallback}&expires={unix_ts}&vh={viewer_hash}&sig={hmac}`
- `MediaStreamService` verifies `sig` with `hash_equals()` and checks `expires > now()`.
- Default TTL: **2 hours**.

---

## 4. HTML Advertisement Sandboxing (Flutter WebView)

1. **No JS Bridges**: Zero `JavaScriptChannel` / `WKScriptMessageHandler` registrations.
2. **Navigation Lockdown**: `NavigationDelegate.onNavigationRequest` blocks `file://`, `intent://`, `tel:`, `sms:`, and auto-redirects. External `https://` clicks open only on user gesture via `url_launcher`.
3. **CSP & Security Headers**: Served with `Content-Security-Policy: default-src 'self' data: https:; object-src 'none'; frame-ancestors 'none';` and `X-Content-Type-Options: nosniff`.
4. **Web Platform Isolation**: Rendered inside `<iframe sandbox="allow-scripts allow-popups">` (without `allow-same-origin`).
5. **Upload Security**: Magic-byte validation via `finfo`, strict MIME allowlist, and configurable size caps (`50 MB` video, `5 MB` image, `1 MB` HTML).