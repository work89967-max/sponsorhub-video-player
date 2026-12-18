# Advertisement Formats & Rendering Lifecycle (Revised)

## 1. Supported Ad Formats

| Ad Format | Key | Creative Types | Linear? (Pauses Main Video) | Skip / Close Behavior |
| --- | --- | --- | --- | --- |
| **Pre-roll** | `pre_roll` | `video` | Yes (`00:00`) | Skip after `skip_after_seconds` |
| **Mid-roll** | `mid_roll` | `video` | Yes (at timestamp) | Skip after `skip_after_seconds` |
| **Post-roll** | `post_roll` | `video` | Yes (on video end) | Skip after `skip_after_seconds` |
| **L-Shaped Ad** | `l_shape` | `image`, `html` | No (shrinks video viewport) | Auto-hide after `duration_seconds` or close button |
| **Fullscreen Ad** | `fullscreen` | `video`, `image`, `html` | Yes (modal overlay) | Skip after `skip_after_seconds` / auto-close at `fullscreen_duration_seconds` |
| **Top-Corner Logo** | `corner_logo` | `image` | No (persistent overlay) | Controlled by `policy.logo_visible` |
| **Bottom Sliding Text** | `bottom_ticker` | `text` | No (marquee bar) | Auto-hides after scroll; repeats every `bottom_text_repeat_seconds` |
| **Overlay / Banner** | `overlay_banner` | `image`, `html` | No (bottom/top overlay) | Close `×` button + auto-hide at `banner_duration_seconds` |
| **Companion Ad** | `companion` | `image`, `html` | No (external widget slot) | Optional dismiss |
| **Rewarded / Interactive** | `rewarded` | `video`, `html` | Yes (user-initiated) | Unskippable; grants reward on completion |
| **HTML Advertisement** | *(any non-linear/fullscreen/rewarded)* | `html` | Depends on format | Rendered in sandboxed WebView |

---

## 2. Format Interaction & Layering Rules

To prevent visual clutter and overlapping ads:
1. **Linear Priority Rule**: Whenever a **linear ad** (`pre_roll`, `mid_roll`, `post_roll`, `fullscreen`, `rewarded`) is active, all **in-player non-linear overlays** (`l_shape`, `corner_logo`, `bottom_ticker`, `overlay_banner`) are **temporarily hidden** and their auto-hide timers are paused. They resume when the main video resumes.
2. **One Overlay Slot at a Time**: `l_shape` and `overlay_banner` do not render simultaneously; if both are scheduled at the same second, `l_shape` takes priority and `overlay_banner` defers by `min_gap_seconds` (or until `l_shape` finishes).
3. **Companion Ad Sync**: `SponsorHubCompanionAdView` updates whenever the active campaign changes and stays visible below/beside the player even during linear ads.

---

## 3. Advertisement Rendering Lifecycle

```mermaid
sequenceDiagram
    participant App as Host Flutter App
    participant Player as SponsorHubVideoPlayer
    participant Sched as AdScheduler
    participant API as Laravel API
    participant Track as TrackingQueue

    App->>Player: Initialize(videoId, contentUrl)
    Player->>API: POST /api/v1/ads/session (X-SH-Client-Id)
    API-->>Player: { session_token }
    Player->>API: POST /api/v1/ads/manifest (Bearer session_token)
    API-->>Player: AdManifest (manifest_token, policy, ads[])
    Player->>Sched: LoadManifest(manifest)

    opt Pre-roll enabled
        Sched->>Player: ShowLinearAd(pre_roll)
        Player->>Track: Enqueue(impression)
        Note over Player: Hide overlays, play video (with MP4 fallback if needed)
    end

    Player->>Player: Play Main Content + Show corner_logo (if logo_visible)
    loop Every 250ms tick (while playing & not buffering)
        Player->>Sched: onTick(position)
        opt Slot due & min_gap satisfied
            Sched->>Player: Emit ShowAd(adItem)
            Player->>Track: Enqueue(impression)
        end
    end

    Player->>Player: Main Content Completed
    opt Post-roll enabled
        Sched->>Player: ShowLinearAd(post_roll)
        Player->>Track: Enqueue(impression)
    end
    Track->>API: POST /api/v1/ads/events (Bearer session_token + manifest_token)
```

---

## 4. Playback Edge Cases

- **Pause / Buffering**: All overlay timers (`banner_duration_seconds`, `fullscreen_duration_seconds`, `l_shape`, `bottom_text_repeat_seconds`) freeze while `isPaused || isBuffering`.
- **Codec / Network Failure**: Falls back to `fallback_media_url`; if that fails too, logs `error` and resumes main video immediately.