<?php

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

it('wires all model relationships and auto-generates uuids', function (): void {
    $client = ApiClient::create(['client_id' => 'mobile_1', 'name' => 'Mobile App']);
    $campaign = AdCampaign::create([
        'title' => 'Launch',
        'status' => CampaignStatus::Active,
        'total_budget_impressions' => 1000,
        'delivered_impressions' => 10,
    ]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::LShape,
        'creative_type' => CreativeType::Image,
        'metadata' => ['side' => 'left'],
    ]);
    $policy = AdPolicy::create([
        'campaign_id' => $campaign->id,
        'preroll_enabled' => true,
    ]);
    $placement = AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => PlacementType::Overlay,
        'trigger_at_seconds' => 30,
    ]);
    $event = AdTrackingEvent::create([
        'event_uuid' => (string) Str::uuid(),
        'manifest_id' => 'man_10',
        'placement_id' => $placement->id,
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'api_client_id' => $client->id,
        'viewer_id' => 'usr_1',
        'video_id' => 'vid_1',
        'event_type' => EventType::Impression,
    ]);
    $freq = AdFrequencyLog::create([
        'campaign_id' => $campaign->id,
        'viewer_id' => 'usr_1',
        'impression_count' => 1,
        'window_start_at' => now(),
        'window_expires_at' => now()->addHours(12),
    ]);

    expect($campaign->uuid)->not->toBeEmpty()
        ->and($creative->uuid)->not->toBeEmpty()
        ->and($policy->scope_key)->toBe("campaign:{$campaign->id}")
        ->and($campaign->creatives)->toHaveCount(1)
        ->and($campaign->policy->id)->toBe($policy->id)
        ->and($campaign->placements)->toHaveCount(1)
        ->and($campaign->trackingEvents)->toHaveCount(1)
        ->and($campaign->frequencyLogs)->toHaveCount(1)
        ->and($creative->campaign->id)->toBe($campaign->id)
        ->and($placement->creative->id)->toBe($creative->id)
        ->and($event->placement->id)->toBe($placement->id)
        ->and($event->apiClient->id)->toBe($client->id)
        ->and($freq->campaign->id)->toBe($campaign->id);
});

it('filters eligible campaigns and policy scopes accurately', function (): void {
    AdCampaign::create([
        'title' => 'Active & Eligible',
        'status' => CampaignStatus::Active,
        'starts_at' => now()->subDay(),
        'ends_at' => now()->addDay(),
        'total_budget_impressions' => 100,
        'delivered_impressions' => 50,
    ]);

    AdCampaign::create([
        'title' => 'Budget Exhausted',
        'status' => CampaignStatus::Active,
        'total_budget_impressions' => 100,
        'delivered_impressions' => 100,
    ]);

    AdCampaign::create([
        'title' => 'Paused',
        'status' => CampaignStatus::Paused,
    ]);

    expect(AdCampaign::eligibleAt()->withinBudget()->count())->toBe(1);

    AdPolicy::create(['scope_key' => 'global']);
    AdPolicy::create(['target_video_id' => 'vid_abc']);

    expect(AdPolicy::global()->count())->toBe(1)
        ->and(AdPolicy::forVideo('vid_abc')->count())->toBe(1);
});
