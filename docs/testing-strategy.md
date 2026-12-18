# Testing Strategy (Revised)

## 1. Independent Package Testability

Both packages are tested **100% independently** with zero dependency on the SponsorHub host application:
- **`sponsorhub-laravel-video-ads`**: Uses **Pest PHP** + **Orchestra Testbench** (in-memory SQLite + MySQL CI matrix).
- **`sponsorhub-flutter-video-player`**: Uses **`flutter_test`** + **`mocktail`** + **`integration_test`**.

---

## 2. Laravel Package Tests (`sponsorhub-laravel-video-ads`)

### 2.1 Unit & Service Tests
- **`SessionTokenServiceTest`**: Mints short-lived tokens, rejects expired/tampered tokens, verifies revocation via Cache blacklist.
- **`ManifestBuilderTest`**:
  - Verifies strict policy resolution order: **Video Override → Campaign Override → Global Default**.
  - Verifies `max_ads_per_video`, `min_gap_seconds` pruning, expired/paused campaign filtering, and `reward_opportunity_id` generation for rewarded ads.
- **`PolicyUniquenessTest`**: Verifies `sh_ads_policies.scope_key = 'global'` rejects creating a second Global Default policy at the database level.
- **`FrequencyCapServiceTest`**:
  - Concurrent first-time frequency log creation (`INSERT IGNORE` / `ON CONFLICT DO NOTHING` + `FOR UPDATE`) never throws duplicate key errors or exceeds `frequency_cap_count`.
  - Duplicate `event_uuid` submissions never increment `sh_ads_frequency_logs.impression_count` or `sh_ads_campaigns.delivered_impressions`.
- **`RewardPlaybackIntegrityTest`** (`TrackingService`):
  - **Forged completion**: Rejects `reward_granted` when no prior `impression` and valid `progress` sequence exist.
  - **Rapid completion**: Rejects `progress` or `reward_granted` when `new_position - last_verified_position > (server_now - last_server_at) + 2s` (e.g., jumping `0s -> 30s` in 2s of server time), even if client `occurred_at` claims 30s elapsed.
  - **Replayed progress**: Rejects/ignores replayed `progress` events (same `event_uuid` or same `playback_position_seconds <= last_verified_position`).
  - **Out-of-order progress**: Rejects `progress` before `impression`, and rejects backward `playback_position_seconds` (e.g., `10s` after `20s`).
  - **Duplicate reward claims**: `dedupe_key` (`SHA256(reward_opportunity_id:viewer_id)`) blocks a second `reward_granted` even with a brand-new `event_uuid`.
  - **Valid completion**: Grants reward only after `impression` + monotonic `progress` heartbeats reach `duration_seconds - 1` within realistic server time.

### 2.2 Feature / Integration Tests
- `POST /api/v1/ads/session`: Rejects unknown/inactive `X-SH-Client-Id` (`401`); returns short-lived Bearer token.
- `POST /api/v1/ads/manifest`: Returns `manifest_token` and signed `media_url` + `fallback_media_url`.
- `POST /api/v1/ads/events`: Rejects missing/tampered `manifest_token` or mismatched `placement_id`; ignores duplicate `event_uuid`; blocks forged/rapid/replayed/out-of-order rewarded events.
- `GET /api/v1/ads/media/{uuid}`:
  - `Range: bytes=0-1023` -> `206 Partial Content`.
  - `Range: bytes=99999999-` -> `416 Range Not Satisfiable`.
  - Expired/tampered `sig` -> `403 Forbidden`.
  - `streaming_driver = nginx` -> sets `X-Accel-Redirect` header.

---

## 3. Flutter Package Tests (`sponsorhub-flutter-video-player`)

### 3.1 Unit Tests
- **`AdSchedulerTest`**: Pre-roll, mid-roll intervals & explicit timestamps, post-roll, forward seek suppression, backward seek no-duplicate, `min_gap_seconds`, `max_ads_per_video`, linear priority hiding overlays, pause/buffering timer freeze.
- **`TrackingClientTest`**: Attaches `session_token`, `manifest_token`, `placement_id`, and `reward_opportunity_id`; emits periodic `progress` heartbeats during rewarded playback; retries failed requests with same `event_uuid`.
- **`CodecFallbackTest`**: Selects `fallback_media_url` proactively on iOS `video_player` or Safari Web; falls back on runtime decode error.

### 3.2 Widget Tests (with `FakePlayerEngine`)
- YouTube-like controls (play/pause, seek bar, duration, fullscreen, loading/error states).
- All 10 format renderers (`pre/mid/post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `SponsorHubCompanionAdView`, `rewarded`, `HtmlWebViewRenderer`).

### 3.3 Cross-Platform Integration Tests
| Platform | Test Scope |
| --- | --- |
| **Android** (Emulator) | WEBM (VP9) & MP4 HTTP 206 playback, fullscreen orientation, WebView `file://` & `intent://` blocking |
| **iOS** (Simulator) | WEBM playback via `media_kit`, MP4 fallback via `video_player`, `WKWebView` sandbox isolation |
| **Flutter Web** (Chrome & Safari) | HTML5 `<video>` playback, CORS preflight, MP4 fallback on Safari, `<iframe sandbox>` isolation |

---

## 4. Shared Contract Tests
- Canonical JSON fixtures (`manifest_v1.json`, `session_v1.json`, `events_v1.json`) validate both Laravel API responses and Flutter `fromJson` models.