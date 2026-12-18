<?php

use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Enums\EventType;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdFrequencyLog;
use SponsorHub\VideoAds\Models\AdPlacement;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\AdTrackingEvent;
use SponsorHub\VideoAds\Models\ApiClient;

it('creates all seven sh_ads tables with expected columns', function (): void {
    $expectedTables = [
        'sh_ads_api_clients',
        'sh_ads_campaigns',
        'sh_ads_creatives',
        'sh_ads_policies',
        'sh_ads_placements',
        'sh_ads_tracking_events',
        'sh_ads_frequency_logs',
    ];

    foreach ($expectedTables as $table) {
        expect(Schema::hasTable($table))->toBeTrue("Missing table: {$table}");
    }

    expect(Schema::hasColumns('sh_ads_policies', ['scope_key', 'campaign_id', 'target_video_id']))->toBeTrue();
    expect(Schema::hasColumns('sh_ads_tracking_events', ['event_uuid', 'dedupe_key', 'manifest_id', 'placement_id']))->toBeTrue();
});

it('enforces single global policy uniqueness via scope_key', function (): void {
    AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => true,
    ]);

    expect(fn () => AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => false,
    ]))->toThrow(QueryException::class);
});

it('enforces unique event_uuid and unique reward dedupe_key on tracking events', function (): void {
    $client = ApiClient::create(['client_id' => 'app_1', 'name' => 'Mobile']);
    $campaign = AdCampaign::create(['title' => 'Summer', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::Rewarded,
        'creative_type' => CreativeType::Video,
        'duration_seconds' => 30,
    ]);
    $placement = AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => PlacementType::PreRoll,
        'trigger_at_seconds' => 0,
    ]);

    $eventUuid = (string) Str::uuid();
    $dedupeKey = AdTrackingEvent::makeRewardDedupeKey('rew_opp_1', 'viewer_1');

    AdTrackingEvent::create([
        'event_uuid' => $eventUuid,
        'dedupe_key' => $dedupeKey,
        'manifest_id' => 'man_1',
        'placement_id' => $placement->id,
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'api_client_id' => $client->id,
        'viewer_id' => 'viewer_1',
        'video_id' => 'vid_1',
        'event_type' => EventType::RewardGranted,
        'playback_position_seconds' => 30,
    ]);

    // Duplicate event_uuid fails
    expect(fn () => AdTrackingEvent::create([
        'event_uuid' => $eventUuid,
        'manifest_id' => 'man_1',
        'placement_id' => $placement->id,
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'api_client_id' => $client->id,
        'viewer_id' => 'viewer_1',
        'video_id' => 'vid_1',
        'event_type' => EventType::RewardGranted,
        'playback_position_seconds' => 30,
    ]))->toThrow(QueryException::class);

    // Different event_uuid but same reward dedupe_key fails
    expect(fn () => AdTrackingEvent::create([
        'event_uuid' => (string) Str::uuid(),
        'dedupe_key' => $dedupeKey,
        'manifest_id' => 'man_1',
        'placement_id' => $placement->id,
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'api_client_id' => $client->id,
        'viewer_id' => 'viewer_1',
        'video_id' => 'vid_1',
        'event_type' => EventType::RewardGranted,
        'playback_position_seconds' => 30,
    ]))->toThrow(QueryException::class);
});

it('enforces unique frequency log per campaign and viewer and cascades on campaign delete', function (): void {
    $campaign = AdCampaign::create(['title' => 'Cap Test', 'status' => CampaignStatus::Active]);

    AdFrequencyLog::create([
        'campaign_id' => $campaign->id,
        'viewer_id' => 'viewer_42',
        'impression_count' => 1,
        'window_start_at' => now(),
        'window_expires_at' => now()->addHours(24),
    ]);

    expect(fn () => AdFrequencyLog::create([
        'campaign_id' => $campaign->id,
        'viewer_id' => 'viewer_42',
        'impression_count' => 2,
        'window_start_at' => now(),
        'window_expires_at' => now()->addHours(24),
    ]))->toThrow(QueryException::class);

    $campaign->forceDelete();

    expect(AdFrequencyLog::count())->toBe(0);
});

it('restricts deleting campaign or placement that has tracking events', function (): void {
    $client = ApiClient::create(['client_id' => 'app_2', 'name' => 'Web']);
    $campaign = AdCampaign::create(['title' => 'Protect Analytics', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
    ]);
    $placement = AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => PlacementType::PreRoll,
        'trigger_at_seconds' => 0,
    ]);

    AdTrackingEvent::create([
        'event_uuid' => (string) Str::uuid(),
        'manifest_id' => 'man_2',
        'placement_id' => $placement->id,
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'api_client_id' => $client->id,
        'viewer_id' => 'viewer_99',
        'video_id' => 'vid_99',
        'event_type' => EventType::Impression,
    ]);

    expect(fn () => $placement->delete())->toThrow(QueryException::class);
    expect(fn () => $campaign->forceDelete())->toThrow(QueryException::class);
});
