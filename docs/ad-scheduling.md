# Advertisement Scheduling & Algorithms (Revised)

## 1. Two-Stage Scheduling Model

Scheduling is split cleanly between **Laravel** (who is eligible) and **Flutter** (when to trigger on the live timeline):

1. **Server-Side Selection (`ManifestBuilder` in Laravel)**:
   - Filters active campaigns within `[starts_at, ends_at]` and under `total_budget_impressions`.
   - Enforces **frequency caps** using `sh_ads_frequency_logs` (`frequency_cap_count` within `frequency_cap_window_hours`).
   - Resolves the **3-tier policy hierarchy** in strict order:
     **`Video Override` (`scope_key = 'video:{video_id}'`) → `Campaign Override` (`scope_key = 'campaign:{campaign_id}'`) → `Global Default` (`scope_key = 'global'`)**.
   - Selects creatives by campaign priority & placement weight, enforcing `max_ads_per_video`.
   - Generates a unique server-side `reward_opportunity_id` for any `rewarded` ad placement and binds all issued `placement_id`s into `manifest_token`.
2. **Client-Side Execution (`AdScheduler` in Flutter)**:
   - Tracks playback position, pause/resume, buffering, and seeks.
   - Enforces `min_gap_seconds` in real time.
   - Prevents the same placement from firing twice during a session.

---

## 2. Server-Side Scheduling Algorithm (`ManifestBuilder`)

```text
Input: video_id, video_duration_seconds, viewer_id, engine, supported_codecs
1. Query Active Campaigns ordered by priority DESC where:
   - status == 'active'
   - now() between starts_at and ends_at (or null)
   - delivered_impressions < total_budget_impressions (or null)
   - viewer's impression_count in sh_ads_frequency_logs (where window_expires_at > now()) < effective_cap
2. Resolve Effective Policy (Strict 3-Tier Order):
   - PrimaryPolicy = Policy(scope_key = 'video:{video_id}')
                  ?? Policy(scope_key = 'campaign:{top_eligible_campaign_id}')
                  ?? Policy(scope_key = 'global')
   (Note: Per-campaign frequency caps also respect Campaign Override -> Global Default)
3. Build Timeline Slots:
   - If PrimaryPolicy.preroll_enabled: add slot at t = 0 (format: pre_roll)
   - Mid-roll slots:
     a. Add explicit PrimaryPolicy.midroll_timestamps where 0 < t < video_duration_seconds
     b. If PrimaryPolicy.midroll_interval_seconds > 0:
        generate t = interval, 2*interval, ... < video_duration_seconds
     c. Merge & sort timestamps; remove any slot closer than PrimaryPolicy.min_gap_seconds to another
   - If PrimaryPolicy.postroll_enabled: add slot at t = video_duration_seconds (format: post_roll)
4. Trim total linear slots to PrimaryPolicy.max_ads_per_video (keeping pre-roll & earliest mid-rolls first).
5. Assign Creatives & Placements to Slots (weighted random by campaign priority & placement weight).
   - Attach fallback_media_url if creative has fallback_file_path.
   - For rewarded placements: generate unique reward_opportunity_id (UUID).
6. Attach Non-Linear / Persistent Ads (corner_logo if PrimaryPolicy.logo_visible, bottom_ticker, overlay_banner, l_shape, companion).
7. Sign manifest_token containing (manifest_id, viewer_id, video_id, issued_placements[{placement_id, creative_uuid, campaign_uuid, reward_opportunity_id}], exp).
8. Return AdManifest JSON.
```

---

## 3. Client-Side Timeline Algorithm (`AdScheduler`)

### 3.1 State Variables
- `Set<int> _playedPlacementIds` — Prevents duplicate playback of the same ad placement in one session.
- `DateTime? _lastAdEndedAt` — Wall-clock timestamp used to enforce `min_gap_seconds` even if the user seeks.
- `Duration _lastPosition` — Tracks previous playback position to detect **seeks** vs normal playback.

### 3.2 Handling Normal Playback, Pause & Buffering
- Position listener ticks every ~250ms while `isPlaying && !isBuffering`.
- If `isPaused` or `isBuffering`, all active overlay timers (`banner_duration_seconds`, `fullscreen_duration_seconds`, `l_shape` duration, `bottom_text_repeat_seconds`) are **paused**.
- An ad slot at `trigger_at_seconds` fires when:
  1. `placement_id` is NOT in `_playedPlacementIds`
  2. `currentPosition.inSeconds >= trigger_at_seconds`
  3. `totalAdsShown < policy.max_ads_per_video`
  4. `_lastAdEndedAt == null || now.difference(_lastAdEndedAt!).inSeconds >= policy.min_gap_seconds`

### 3.3 Handling User Seeks (Forward & Backward)
1. **Forward Seek across multiple mid-rolls**:
   - Mark all skipped mid-roll `placement_id`s earlier than `newPosition` as skipped/suppressed (`playLatestSkippedMidroll: false` by default).
   - Never fire multiple mid-rolls back-to-back.
2. **Backward Seek**:
   - Because `_playedPlacementIds` already contains ads the user has seen, seeking backward will **not** re-trigger already-watched ads (duplicate ad prevention).
3. **Seek into End of Video**:
   - Post-roll triggers only when the main content naturally reaches `completed` state (or within the final 1 second of playback).

### 3.4 Bottom Sliding Text Repeat Loop
- Triggers first at its `trigger_at_seconds` (e.g., `60s`).
- After finishing its scroll duration, schedules the next display after `policy.bottom_text_repeat_seconds` of **active playback time** (pauses countdown when video is paused).