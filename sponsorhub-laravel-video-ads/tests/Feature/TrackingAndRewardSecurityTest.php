<?php

use Illuminate\Foundation\Auth\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdFrequencyLog;
use SponsorHub\VideoAds\Models\AdPlacement;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\ApiClient;
use SponsorHub\VideoAds\Services\FrequencyCapService;
use SponsorHub\VideoAds\Services\ManifestBuilderService;
use SponsorHub\VideoAds\Services\SessionTokenService;

function setupManifestForTracking(AdFormat $format = AdFormat::Rewarded, int $duration = 20): array
{
    ApiClient::create(['client_id' => 'trk_app', 'name' => 'Tracking App', 'is_active' => true]);
    $token = app(SessionTokenService::class)->issueToken('trk_app', 'usr_t1', 'dev_t1')['session_token'];

    $campaign = AdCampaign::create([
        'title' => 'Track Camp',
        'status' => CampaignStatus::Active,
        'total_budget_impressions' => 100,
        'delivered_impressions' => 0,
    ]);

    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => $format,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/ad.webm',
        'mime_type' => 'video/webm',
        'duration_seconds' => $duration,
    ]);

    $placement = AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => $format === AdFormat::Rewarded ? PlacementType::Overlay : PlacementType::PreRoll,
        'trigger_at_seconds' => 0,
    ]);

    $manifest = app(ManifestBuilderService::class)->build('vid_t1', 600, 'usr_t1');

    return [$token, $campaign, $creative, $placement, $manifest];
}

it('handles duplicate events without double-counting frequency caps or campaign budgets', function (): void {
    [$token, $campaign, $creative, $placement, $manifest] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $slotId = $manifest['ads'][0]['slot_id'];

    $eventUuid = (string) Str::uuid();
    $payload = [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => $eventUuid,
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
            'playback_position_seconds' => 0,
        ]],
    ];

    $this->withToken($token)->postJson('/api/v1/ads/events', $payload)
        ->assertOk()
        ->assertJsonPath('data.accepted', 1)
        ->assertJsonPath('data.duplicates_ignored', 0);

    // Retry same event_uuid
    $this->withToken($token)->postJson('/api/v1/ads/events', $payload)
        ->assertOk()
        ->assertJsonPath('data.accepted', 0)
        ->assertJsonPath('data.duplicates_ignored', 1);

    expect($campaign->fresh()->delivered_impressions)->toBe(1)
        ->and(AdFrequencyLog::where('campaign_id', $campaign->id)->where('viewer_id', 'usr_t1')->value('impression_count'))->toBe(1);
});

it('handles concurrent first-time frequency log creation safely inside transactions', function (): void {
    $campaign = AdCampaign::create(['title' => 'Conc', 'status' => CampaignStatus::Active]);
    $service = app(FrequencyCapService::class);

    $count1 = DB::transaction(fn () => $service->recordImpression($campaign->id, 'usr_conc', 24));
    $count2 = DB::transaction(fn () => $service->recordImpression($campaign->id, 'usr_conc', 24));

    expect($count1)->toBe(1)
        ->and($count2)->toBe(2)
        ->and(AdFrequencyLog::where('campaign_id', $campaign->id)->where('viewer_id', 'usr_conc')->count())->toBe(1);
});

it('rejects invalid placement_id and unknown slot_id not present in manifest_token', function (): void {
    [$token, $campaign, $creative, $placement, $manifest] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $slotId = $manifest['ads'][0]['slot_id'];

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $slotId,
                'placement_id' => 999999,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'impression',
            ],
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => 'slot_forged_123456',
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'impression',
            ],
        ],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 2);
});

it('blocks forged, rapid, replayed, and out-of-order rewarded events and prevents duplicate reward claims', function (): void {
    [$token, $campaign, $creative, $placement, $manifest] = setupManifestForTracking(AdFormat::Rewarded, 20);
    $slotId = $manifest['ads'][0]['slot_id'];
    $rewardOppId = $manifest['ads'][0]['reward_opportunity_id'];

    $sendEvent = function (string $type, int $pos, ?string $uuid = null, ?string $occurredAt = null) use ($token, $manifest, $slotId, $placement, $campaign, $creative, $rewardOppId) {
        return $this->withToken($token)->postJson('/api/v1/ads/events', [
            'manifest_token' => $manifest['manifest_token'],
            'events' => [[
                'event_uuid' => $uuid ?? (string) Str::uuid(),
                'slot_id' => $slotId,
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => $type,
                'playback_position_seconds' => $pos,
                'reward_opportunity_id' => $rewardOppId,
                'occurred_at' => $occurredAt,
            ]],
        ]);
    };

    $sendEvent('progress', 5)->assertOk()->assertJsonPath('data.rejected', 1);
    $sendEvent('reward_granted', 20, null, now()->addMinutes(5)->toIso8601ZuluString())
        ->assertOk()->assertJsonPath('data.rejected', 1);

    $sendEvent('impression', 0)->assertOk()->assertJsonPath('data.accepted', 1);
    $sendEvent('progress', 19)->assertOk()->assertJsonPath('data.rejected', 1);

    $this->travel(10)->seconds();
    $progressUuid = (string) Str::uuid();
    $sendEvent('progress', 10, $progressUuid)->assertOk()->assertJsonPath('data.accepted', 1);
    $sendEvent('progress', 10, $progressUuid)->assertOk()->assertJsonPath('data.duplicates_ignored', 1);
    $sendEvent('progress', 5)->assertOk()->assertJsonPath('data.rejected', 1);

    $this->travel(10)->seconds();
    $sendEvent('progress', 20)->assertOk()->assertJsonPath('data.accepted', 1);
    $sendEvent('reward_granted', 20)->assertOk()->assertJsonPath('data.accepted', 1);
    $sendEvent('reward_granted', 20)->assertOk()->assertJsonPath('data.rejected', 1);
});

it('prevents same-slot impression, click, and complete replay with different event uuids', function (): void {
    [$token, $campaign, $creative, $placement, $manifest] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $slotId = $manifest['ads'][0]['slot_id'];

    $send = fn (string $type) => $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => $type,
        ]],
    ]);

    // Click and complete without prior impression -> rejected
    $send('click')->assertOk()->assertJsonPath('data.rejected', 1);
    $send('complete')->assertOk()->assertJsonPath('data.rejected', 1);

    // 1st impression accepted
    $send('impression')->assertOk()->assertJsonPath('data.accepted', 1);

    // 2nd impression for same slot with new event_uuid -> rejected, no double billing
    $send('impression')->assertOk()->assertJsonPath('data.rejected', 1);

    // 1st click & complete accepted
    $send('click')->assertOk()->assertJsonPath('data.accepted', 1);
    $send('complete')->assertOk()->assertJsonPath('data.accepted', 1);

    // Duplicate click & complete with new event_uuid -> rejected
    $send('click')->assertOk()->assertJsonPath('data.rejected', 1);
    $send('complete')->assertOk()->assertJsonPath('data.rejected', 1);

    expect($campaign->fresh()->delivered_impressions)->toBe(1)
        ->and(AdFrequencyLog::where('campaign_id', $campaign->id)->where('viewer_id', 'usr_t1')->value('impression_count'))->toBe(1);
});

it('allows distinct mid-roll slots sharing the same placement_id and isolates slot impressions', function (): void {
    ApiClient::create(['client_id' => 'mid_app', 'name' => 'Mid App', 'is_active' => true]);
    $token = app(SessionTokenService::class)->issueToken('mid_app', 'usr_mid', 'dev_mid')['session_token'];

    $campaign = AdCampaign::create(['title' => 'Mid Camp', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::MidRoll,
        'creative_type' => CreativeType::Video,
        'duration_seconds' => 15,
    ]);
    $placement = AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => PlacementType::MidRoll,
        'trigger_at_seconds' => 0,
    ]);

    AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => false,
        'postroll_enabled' => false,
        'midroll_timestamps' => [180, 300, 600],
        'min_gap_seconds' => 60,
        'max_ads_per_video' => 5,
    ]);

    $manifest = app(ManifestBuilderService::class)->build('vid_mid', 700, 'usr_mid');
    $ads = $manifest['ads'];

    expect($ads)->toHaveCount(3);
    $slotIds = collect($ads)->pluck('slot_id')->unique()->values()->all();
    expect($slotIds)->toHaveCount(3);

    // Record impression on slot 0 and slot 1 (sharing the same placement_id) -> both accepted
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $slotIds[0],
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_mid',
                'event_type' => 'impression',
            ],
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $slotIds[1],
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_mid',
                'event_type' => 'impression',
            ],
        ],
    ])->assertOk()->assertJsonPath('data.accepted', 2);

    // Click on slot 2 (which has NO impression, even though slots 0 & 1 do) -> rejected!
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotIds[2],
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_mid',
            'event_type' => 'click',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 1);
});

it('rejects impression at ingestion when campaign budget is exhausted without incrementing frequency or events', function (): void {
    [$token, $campaign, $creative, $placement, $manifest1] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $campaign->update(['total_budget_impressions' => 1, 'delivered_impressions' => 0]);

    $manifest2 = app(ManifestBuilderService::class)->build('vid_t1', 600, 'usr_t1');

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest1['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $manifest1['ads'][0]['slot_id'],
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 1);

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest2['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $manifest2['ads'][0]['slot_id'],
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 1);

    expect($campaign->fresh()->delivered_impressions)->toBe(1)
        ->and(DB::table('sh_ads_tracking_events')->where('campaign_id', $campaign->id)->count())->toBe(1)
        ->and(AdFrequencyLog::where('campaign_id', $campaign->id)->where('viewer_id', 'usr_t1')->value('impression_count'))->toBe(1);
});

it('enforces frequency cap at event ingestion and never exceeds configured cap', function (): void {
    [$token, $campaign, $creative, $placement, $manifest1] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $campaign->update(['total_budget_impressions' => 100]);

    AdPolicy::create([
        'scope_key' => "campaign:{$campaign->id}",
        'campaign_id' => $campaign->id,
        'frequency_cap_count' => 2,
        'frequency_cap_window_hours' => 24,
    ]);

    $manifest2 = app(ManifestBuilderService::class)->build('vid_t1', 600, 'usr_t1');
    $manifest3 = app(ManifestBuilderService::class)->build('vid_t1', 600, 'usr_t1');

    foreach ([$manifest1, $manifest2] as $m) {
        $this->withToken($token)->postJson('/api/v1/ads/events', [
            'manifest_token' => $m['manifest_token'],
            'events' => [[
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $m['ads'][0]['slot_id'],
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'impression',
            ]],
        ])->assertOk()->assertJsonPath('data.accepted', 1);
    }

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest3['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $manifest3['ads'][0]['slot_id'],
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 1);

    expect($campaign->fresh()->delivered_impressions)->toBe(2)
        ->and(DB::table('sh_ads_tracking_events')->where('campaign_id', $campaign->id)->count())->toBe(2)
        ->and(AdFrequencyLog::where('campaign_id', $campaign->id)->where('viewer_id', 'usr_t1')->value('impression_count'))->toBe(2);
});

it('rejects rewarded creatives with null, zero, or negative duration_seconds', function (): void {
    ApiClient::create(['client_id' => 'dur_app', 'name' => 'Dur App', 'is_active' => true]);
    $token = app(SessionTokenService::class)->issueToken('dur_app', 'usr_d1', 'dev_d1')['session_token'];
    $campaign = AdCampaign::create(['title' => 'Dur Camp', 'status' => CampaignStatus::Active]);

    foreach ([null, 0, -5] as $badDuration) {
        $creative = AdCreative::create([
            'campaign_id' => $campaign->id,
            'ad_format' => AdFormat::Rewarded,
            'creative_type' => CreativeType::Video,
            'duration_seconds' => $badDuration,
        ]);
        $placement = AdPlacement::create([
            'campaign_id' => $campaign->id,
            'creative_id' => $creative->id,
            'placement_type' => PlacementType::Overlay,
            'trigger_at_seconds' => 0,
        ]);

        $manifest = app(ManifestBuilderService::class)->build('vid_d1', 600, 'usr_d1');
        $ad = collect($manifest['ads'])->firstWhere('creative_uuid', $creative->uuid);

        $this->withToken($token)->postJson('/api/v1/ads/events', [
            'manifest_token' => $manifest['manifest_token'],
            'events' => [[
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $ad['slot_id'],
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_d1',
                'event_type' => 'impression',
            ]],
        ])->assertOk()->assertJsonPath('data.accepted', 1);

        $this->withToken($token)->postJson('/api/v1/ads/events', [
            'manifest_token' => $manifest['manifest_token'],
            'events' => [
                [
                    'event_uuid' => (string) Str::uuid(),
                    'slot_id' => $ad['slot_id'],
                    'placement_id' => $placement->id,
                    'campaign_uuid' => $campaign->uuid,
                    'creative_uuid' => $creative->uuid,
                    'video_id' => 'vid_d1',
                    'event_type' => 'progress',
                    'playback_position_seconds' => 1,
                    'reward_opportunity_id' => $ad['reward_opportunity_id'],
                ],
                [
                    'event_uuid' => (string) Str::uuid(),
                    'slot_id' => $ad['slot_id'],
                    'placement_id' => $placement->id,
                    'campaign_uuid' => $campaign->uuid,
                    'creative_uuid' => $creative->uuid,
                    'video_id' => 'vid_d1',
                    'event_type' => 'reward_granted',
                    'playback_position_seconds' => 1,
                    'reward_opportunity_id' => $ad['reward_opportunity_id'],
                ],
            ],
        ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 2);
    }
});

it('rejects cross-viewer, expired, wrong-video, mismatched-creative, and cross-manifest reward replays and handles partial batches', function (): void {
    [$token, $campaign, $creative, $placement, $manifest1] = setupManifestForTracking(AdFormat::Rewarded, 20);
    $slotId1 = $manifest1['ads'][0]['slot_id'];
    $rewardOppId1 = $manifest1['ads'][0]['reward_opportunity_id'];

    $manifest2 = app(ManifestBuilderService::class)->build('vid_t1', 600, 'usr_t1');
    $slotId2 = $manifest2['ads'][0]['slot_id'];

    $otherCreative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
    ]);

    // 1. Cross-viewer manifest replay
    $otherToken = app(SessionTokenService::class)->issueToken('trk_app', 'usr_other', 'dev_other')['session_token'];
    $this->withToken($otherToken)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest1['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId1,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk()->assertJsonPath('data.rejected', 1);

    // 2. Wrong video_id and wrong creative_uuid
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest1['manifest_token'],
        'events' => [
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $slotId1,
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_wrong',
                'event_type' => 'impression',
            ],
            [
                'event_uuid' => (string) Str::uuid(),
                'slot_id' => $slotId1,
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $otherCreative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'impression',
            ],
        ],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 2);

    // 3. Partial batch: 1 valid impression + 1 invalid slot_id
    $validUuid = (string) Str::uuid();
    $invalidUuid = (string) Str::uuid();
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest1['manifest_token'],
        'events' => [
            [
                'event_uuid' => $validUuid,
                'slot_id' => $slotId1,
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'impression',
            ],
            [
                'event_uuid' => $invalidUuid,
                'slot_id' => 'slot_bad',
                'placement_id' => $placement->id,
                'campaign_uuid' => $campaign->uuid,
                'creative_uuid' => $creative->uuid,
                'video_id' => 'vid_t1',
                'event_type' => 'click',
            ],
        ],
    ])->assertOk()->assertJsonPath('data.accepted', 1)->assertJsonPath('data.rejected', 1);

    expect(DB::table('sh_ads_tracking_events')->where('event_uuid', $validUuid)->exists())->toBeTrue()
        ->and(DB::table('sh_ads_tracking_events')->where('event_uuid', $invalidUuid)->exists())->toBeFalse();

    // 4. Cross-manifest reward_opportunity_id replay
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest2['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId2,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 1);

    $this->travel(5)->seconds();
    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest2['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId2,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'progress',
            'playback_position_seconds' => 5,
            'reward_opportunity_id' => $rewardOppId1,
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 1);

    // 5. Expired manifest_token
    $this->travel(7300)->seconds();
    $freshSession = app(SessionTokenService::class)->issueToken('trk_app', 'usr_t1', 'dev_t1')['session_token'];
    $this->withToken($freshSession)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest1['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId1,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'click',
        ]],
    ])->assertOk()->assertJsonPath('data.accepted', 0)->assertJsonPath('data.rejected', 1);
});

it('returns campaign analytics summary and enforces events rate limit', function (): void {
    config()->set('video-ads.rate_limits.events', 2);

    [$token, $campaign, $creative, $placement, $manifest] = setupManifestForTracking(AdFormat::PreRoll, 15);
    $slotId = $manifest['ads'][0]['slot_id'];

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'impression',
        ]],
    ])->assertOk();

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'click',
        ]],
    ])->assertOk();

    $this->withToken($token)->postJson('/api/v1/ads/events', [
        'manifest_token' => $manifest['manifest_token'],
        'events' => [[
            'event_uuid' => (string) Str::uuid(),
            'slot_id' => $slotId,
            'placement_id' => $placement->id,
            'campaign_uuid' => $campaign->uuid,
            'creative_uuid' => $creative->uuid,
            'video_id' => 'vid_t1',
            'event_type' => 'complete',
        ]],
    ])->assertStatus(429);

    app()->singleton(AdAuthorizationContract::class, fn () => new class implements AdAuthorizationContract
    {
        public function canManageAds(mixed $user): bool
        {
            return true;
        }
    });

    $admin = new User;
    $admin->id = 1;

    $this->actingAs($admin)
        ->getJson("/api/v1/ads/admin/analytics/summary?campaign_uuid={$campaign->uuid}")
        ->assertOk()
        ->assertJsonPath('data.impressions', 1)
        ->assertJsonPath('data.clicks', 1)
        ->assertJsonPath('data.ctr', 100);
});
