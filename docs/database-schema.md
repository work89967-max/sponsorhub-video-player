# Database Schema — `sponsorhub-laravel-video-ads` (Revised)

## 1. Design Principles

- **Zero Collision**: All 7 tables use the `sh_ads_` prefix.
- **Zero Embedded Client Secrets**: `sh_ads_api_clients` stores public `client_id` and origin/bundle allowlists—never a secret shared with mobile binaries.
- **Strict Referential Integrity**: Every foreign key specifies explicit `ON DELETE` behavior (`CASCADE` or `RESTRICT`).
- **True Global Uniqueness**: `sh_ads_policies` uses a non-null `scope_key` column so SQL `NULL != NULL` cannot allow duplicate Global Default policies.
- **Concurrency & Double-Count Protection**: Atomic `INSERT IGNORE` / `ON CONFLICT DO NOTHING` + `FOR UPDATE` locking + unique deduplication keys prevent race conditions on budgets, first-time frequency logs, and rewarded events.

---

## 2. Entity-Relationship (ER) Diagram

```mermaid
erDiagram
    sh_ads_api_clients ||--o{ sh_ads_tracking_events : "originates"
    sh_ads_campaigns ||--o{ sh_ads_creatives : "contains"
    sh_ads_campaigns ||--o| sh_ads_policies : "overrides"
    sh_ads_campaigns ||--o{ sh_ads_placements : "schedules"
    sh_ads_creatives ||--o{ sh_ads_placements : "assigned_to"
    sh_ads_placements ||--o{ sh_ads_tracking_events : "records"
    sh_ads_campaigns ||--o{ sh_ads_tracking_events : "tracks"
    sh_ads_creatives ||--o{ sh_ads_tracking_events : "tracks"
    sh_ads_campaigns ||--o{ sh_ads_frequency_logs : "caps"

    sh_ads_api_clients {
        bigint id PK
        string client_id UK
        string name
        json allowed_origins
        json allowed_bundle_ids
        integer token_ttl_seconds
        boolean is_active
        timestamp created_at
    }

    sh_ads_campaigns {
        bigint id PK
        uuid uuid UK
        string title
        string status "draft|active|paused|archived"
        timestamp starts_at
        timestamp ends_at
        smallint priority
        bigint total_budget_impressions
        bigint delivered_impressions
        timestamp created_at
    }

    sh_ads_creatives {
        bigint id PK
        uuid uuid UK
        bigint campaign_id FK
        string ad_format
        string creative_type "video|image|html|text"
        string file_path
        string fallback_file_path
        string mime_type
        string fallback_mime_type
        bigint file_size_bytes
        integer duration_seconds
        mediumtext html_content
        string ticker_text
        string click_url
        json metadata
        boolean is_active
        timestamp created_at
    }

    sh_ads_policies {
        bigint id PK
        string scope_key UK "global | campaign:{id} | video:{id}"
        bigint campaign_id FK
        string target_video_id
        boolean preroll_enabled
        boolean postroll_enabled
        integer midroll_interval_seconds
        json midroll_timestamps
        smallint max_ads_per_video
        smallint skip_after_seconds
        integer min_gap_seconds
        smallint banner_duration_seconds
        smallint fullscreen_duration_seconds
        boolean logo_visible
        integer bottom_text_repeat_seconds
        smallint frequency_cap_count
        smallint frequency_cap_window_hours
        timestamp created_at
    }

    sh_ads_placements {
        bigint id PK
        bigint campaign_id FK
        bigint creative_id FK
        string placement_type
        integer trigger_at_seconds
        smallint weight
        boolean is_active
    }

    sh_ads_tracking_events {
        bigint id PK
        uuid event_uuid UK
        string dedupe_key UK "Nullable; unique SHA256(reward_opportunity_id:viewer_id)"
        string manifest_id
        bigint placement_id FK
        bigint campaign_id FK
        bigint creative_id FK
        bigint api_client_id FK
        string viewer_id
        string video_id
        string event_type
        integer playback_position_seconds
        string ip_hash
        string user_agent_hash
        json metadata
        timestamp occurred_at
        timestamp created_at "Server-trusted timestamp"
    }

    sh_ads_frequency_logs {
        bigint id PK
        bigint campaign_id FK
        string viewer_id
        integer impression_count
        timestamp window_start_at
        timestamp window_expires_at
    }
```

---

## 3. Detailed Table Review (Indexes, Foreign Keys & Concurrency)

### 3.1 `sh_ads_api_clients`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `client_id` | `VARCHAR(64)` **UNIQUE** | Public identifier sent in `X-SH-Client-Id` |
| `name` | `VARCHAR(120)` | e.g., `SponsorHub Mobile` |
| `allowed_origins` | `JSON` Nullable | CORS origin allowlist for Flutter Web |
| `allowed_bundle_ids` | `JSON` Nullable | Package/Bundle ID allowlist for Android/iOS |
| `token_ttl_seconds` | `INT UNSIGNED` DEFAULT `1800` | Session token lifetime (30 min) |
| `is_active` | `BOOLEAN` DEFAULT `true` | Index: `idx_client_active (client_id, is_active)` |

### 3.2 `sh_ads_campaigns`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `uuid` | `CHAR(36)` **UNIQUE** | Public identifier |
| `status` | `VARCHAR(32)` | `draft`, `active`, `paused`, `archived` |
| `starts_at` / `ends_at` | `TIMESTAMP` Nullable | Campaign schedule window |
| `priority` | `SMALLINT UNSIGNED` DEFAULT `10` | Higher wins |
| `total_budget_impressions` | `BIGINT UNSIGNED` Nullable | Null = unlimited |
| `delivered_impressions` | `BIGINT UNSIGNED` DEFAULT `0` | Updated atomically only on non-duplicate impressions |
| **Index** | `idx_campaign_eligibility` | `(status, starts_at, ends_at, priority)` |

### 3.3 `sh_ads_creatives`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `uuid` | `CHAR(36)` **UNIQUE** | Public identifier |
| `campaign_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_campaigns(id) ON DELETE CASCADE` |
| `ad_format` | `VARCHAR(40)` | `pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion`, `rewarded` |
| `creative_type` | `VARCHAR(20)` | `video`, `image`, `html`, `text` |
| `file_path` / `fallback_file_path` | `VARCHAR(500)` Nullable | Primary (e.g. WEBM) & Fallback (e.g. MP4) |
| `mime_type` / `fallback_mime_type` | `VARCHAR(100)` Nullable | e.g., `video/webm`, `video/mp4` |
| **Index** | `idx_creative_lookup` | `(campaign_id, ad_format, is_active)` |

### 3.4 `sh_ads_policies`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `scope_key` | `VARCHAR(160)` **UNIQUE NOT NULL** | Deterministic scope key: `'global'`, `'campaign:{campaign_id}'`, or `'video:{target_video_id}'`. Guarantees only ONE Global Default policy can exist in SQL! |
| `campaign_id` | `BIGINT UNSIGNED` **FK** Nullable | `REFERENCES sh_ads_campaigns(id) ON DELETE CASCADE` |
| `target_video_id` | `VARCHAR(120)` Nullable | Host video ID override |
| **Index** | `idx_policy_video` | `(target_video_id)` |
| **Index** | `idx_policy_campaign` | `(campaign_id)` |

> **Why `scope_key` is needed (Beginner-Friendly Explanation):**
> In SQL, `UNIQUE (campaign_id, target_video_id)` does **not** stop two rows from both having `(NULL, NULL)` because SQL treats every `NULL` as "unknown" and unequal to another `NULL`. By adding a non-null `scope_key = 'global'`, the database strictly enforces that only one Global Default policy can ever exist.

### 3.5 `sh_ads_placements`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `campaign_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_campaigns(id) ON DELETE CASCADE` |
| `creative_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_creatives(id) ON DELETE CASCADE` |
| `placement_type` | `VARCHAR(32)` | `pre_roll`, `mid_roll`, `post_roll`, `overlay`, `companion` |
| `trigger_at_seconds` | `INT UNSIGNED` DEFAULT `0` | Non-null (`0` for pre-roll/overlays) |
| `weight` | `SMALLINT UNSIGNED` DEFAULT `100` | Weighted rotation |
| **Unique Constraint** | `uq_placement_slot` | `UNIQUE (campaign_id, creative_id, placement_type, trigger_at_seconds)` |
| **Index** | `idx_placement_active` | `(campaign_id, placement_type, is_active)` |

### 3.6 `sh_ads_tracking_events`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `event_uuid` | `CHAR(36)` **UNIQUE** | Client idempotency key (prevents retry duplicates) |
| `dedupe_key` | `CHAR(64)` **UNIQUE** Nullable | Set to `SHA256(reward_opportunity_id + ':' + viewer_id)` for `reward_granted` events; NULL for non-reward events |
| `manifest_id` | `VARCHAR(64)` | Links event to issued manifest |
| `placement_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_placements(id) ON DELETE RESTRICT` (validated against `manifest_token`) |
| `campaign_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_campaigns(id) ON DELETE RESTRICT` |
| `creative_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_creatives(id) ON DELETE RESTRICT` |
| `api_client_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_api_clients(id) ON DELETE RESTRICT` |
| `created_at` | `TIMESTAMP` | **Server-trusted timestamp** used for reward elapsed-time verification |
| **Indexes** | `idx_analytics`, `idx_manifest_placement`, `idx_viewer_history` | `(campaign_id, event_type, occurred_at)`, `(manifest_id, placement_id, creative_id, event_type)`, `(viewer_id, creative_id, occurred_at)` |

### 3.7 `sh_ads_frequency_logs`
| Column / Constraint | Type / Rule | Notes |
| --- | --- | --- |
| `id` | `BIGINT UNSIGNED` PK | Auto-increment |
| `campaign_id` | `BIGINT UNSIGNED` **FK** | `REFERENCES sh_ads_campaigns(id) ON DELETE CASCADE` |
| `viewer_id` | `VARCHAR(128)` | User ID or device ID |
| `impression_count` | `INT UNSIGNED` DEFAULT `0` | Current count in window |
| `window_start_at` | `TIMESTAMP` | Window start |
| `window_expires_at` | `TIMESTAMP` | Window end |
| **Unique Constraint** | `uq_freq_campaign_viewer` | `UNIQUE (campaign_id, viewer_id)` |
| **Index** | `idx_freq_expires` | `(window_expires_at)` |

#### Safe Atomic Concurrency Flow (First-Time Creation + Deduplication)
Inside `DB::transaction()`:
1. **Insert tracking event first** using `INSERT IGNORE` / `ON CONFLICT (event_uuid) DO NOTHING`.
2. Check `affected_rows`:
   - If `affected_rows === 0`: it is a **duplicate event**. Exit immediately—**never** increment `sh_ads_frequency_logs` or `sh_ads_campaigns.delivered_impressions`.
3. If `affected_rows === 1` and `event_type === 'impression'`:
   - **Safe first-time row creation**: Execute `INSERT IGNORE` / `ON CONFLICT (campaign_id, viewer_id) DO NOTHING` with `(campaign_id, viewer_id, impression_count = 0, window_start_at = now(), window_expires_at = now() + cap_window)`. (Two concurrent first-time requests will never crash on duplicate key!)
   - **Lock & update**: `SELECT * FROM sh_ads_frequency_logs WHERE campaign_id = ? AND viewer_id = ? FOR UPDATE`.
     - If `window_expires_at < now()`, reset `impression_count = 1`, `window_start_at = now()`, `window_expires_at = now() + cap_window`.
     - Else increment `impression_count = impression_count + 1`.
   - **Atomic budget increment**:
     ```sql
     UPDATE sh_ads_campaigns
     SET delivered_impressions = delivered_impressions + 1
     WHERE id = ?
       AND (total_budget_impressions IS NULL OR delivered_impressions < total_budget_impressions);
     ```