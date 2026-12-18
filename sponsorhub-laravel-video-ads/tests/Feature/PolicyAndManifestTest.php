<?php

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
use SponsorHub\VideoAds\Services\ManifestBuilderService;
use SponsorHub\VideoAds\Services\PolicyResolverService;
use SponsorHub\VideoAds\Services\SessionTokenService;

it('resolves policies in strict order: video override -> campaign override -> global default', function (): void {
    $campaign = AdCampaign::create(['title' => 'C1', 'status' => CampaignStatus::Active]);

    AdPolicy::create([
        'scope_key' => 'global',
        'max_ads_per_video' => 5,
    ]);
    AdPolicy::create([
        'scope_key' => "campaign:{$campaign->id}",
        'campaign_id' => $campaign->id,
        'max_ads_per_video' => 3,
    ]);
    AdPolicy::create([
        'scope_key' => 'video:vid_vip',
        'target_video_id' => 'vid_vip',
        'max_ads_per_video' => 1,
    ]);

    $resolver = app(PolicyResolverService::class);

    // 1. Video Override wins over Campaign & Global
    expect($resolver->resolve('vid_vip', $campaign->id)['max_ads_per_video'])->toBe(1);

    // 2. Campaign Override wins over Global when no Video Override exists
    expect($resolver->resolve('vid_normal', $campaign->id)['max_ads_per_video'])->toBe(3);

    // 3. Global Default used when neither Video nor Campaign override exists
    expect($resolver->resolve('vid_normal', 99999)['max_ads_per_video'])->toBe(5);
});

it('builds manifest with eligible campaigns, mid-roll scheduling, fallback urls, and rate limits', function (): void {
    config()->set('video-ads.rate_limits.manifest', 2);

    ApiClient::create(['client_id' => 'app_m', 'name' => 'Mobile', 'is_active' => true]);
    $token = app(SessionTokenService::class)->issueToken('app_m', 'usr_m1', 'dev_m1')['session_token'];

    // Eligible campaign
    $eligible = AdCampaign::create([
        'title' => 'Eligible',
        'status' => CampaignStatus::Active,
        'priority' => 20,
        'total_budget_impressions' => 100,
        'delivered_impressions' => 10,
    ]);

    // Exhausted campaign (must be excluded)
    $exhausted = AdCampaign::create([
        'title' => 'Exhausted',
        'status' => CampaignStatus::Active,
        'priority' => 99,
        'total_budget_impressions' => 10,
        'delivered_impressions' => 10,
    ]);

    // Frequency-capped campaign (must be excluded for usr_m1)
    $capped = AdCampaign::create([
        'title' => 'Capped',
        'status' => CampaignStatus::Active,
        'priority' => 99,
    ]);
    AdFrequencyLog::create([
        'campaign_id' => $capped->id,
        'viewer_id' => 'usr_m1',
        'impression_count' => 3,
        'window_start_at' => now()->subHour(),
        'window_expires_at' => now()->addHours(23),
    ]);

    $preCreative = AdCreative::create([
        'campaign_id' => $eligible->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/pre.webm',
        'mime_type' => 'video/webm',
        'fallback_file_path' => 'video/pre.mp4',
        'fallback_mime_type' => 'video/mp4',
        'duration_seconds' => 15,
    ]);
    $midCreative = AdCreative::create([
        'campaign_id' => $eligible->id,
        'ad_format' => AdFormat::MidRoll,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/mid.webm',
        'mime_type' => 'video/webm',
        'duration_seconds' => 15,
    ]);
    $rewardCreative = AdCreative::create([
        'campaign_id' => $eligible->id,
        'ad_format' => AdFormat::Rewarded,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/rew.webm',
        'mime_type' => 'video/webm',
        'duration_seconds' => 30,
    ]);

    // Excluded creatives on exhausted/capped campaigns
    $exCreative = AdCreative::create([
        'campaign_id' => $exhausted->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
    ]);
    AdPlacement::create([
        'campaign_id' => $exhausted->id,
        'creative_id' => $exCreative->id,
        'placement_type' => PlacementType::PreRoll,
        'trigger_at_seconds' => 0,
    ]);

    AdPlacement::create([
        'campaign_id' => $eligible->id,
        'creative_id' => $preCreative->id,
        'placement_type' => PlacementType::PreRoll,
        'trigger_at_seconds' => 0,
    ]);
    AdPlacement::create([
        'campaign_id' => $eligible->id,
        'creative_id' => $midCreative->id,
        'placement_type' => PlacementType::MidRoll,
        'trigger_at_seconds' => 0,
    ]);
    AdPlacement::create([
        'campaign_id' => $eligible->id,
        'creative_id' => $rewardCreative->id,
        'placement_type' => PlacementType::Overlay,
        'trigger_at_seconds' => 0,
    ]);

    AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => true,
        'postroll_enabled' => false,
        'midroll_interval_seconds' => 300,
        'midroll_timestamps' => [50, 180], // 50 is < min_gap(120) from pre-roll(0), so pruned!
        'min_gap_seconds' => 120,
        'max_ads_per_video' => 4,
    ]);

    $res = $this->withToken($token)->postJson('/api/v1/ads/manifest', [
        'video_id' => 'vid_100',
        'video_duration_seconds' => 650,
        'platform' => 'ios',
        'engine' => 'media_kit',
    ])->assertOk();

    $ads = $res->json('data.ads');
    $manifestToken = $res->json('data.manifest_token');

    expect(app(ManifestBuilderService::class)->verifyManifestToken($manifestToken))->not->toBeNull()
        ->and(collect($ads)->pluck('campaign_uuid')->unique()->all())->toBe([$eligible->uuid])
        ->and(collect($ads)->where('ad_format', 'pre_roll')->first()['fallback_media_url'])->not->toBeNull()
        ->and(collect($ads)->where('ad_format', 'mid_roll')->pluck('trigger_at_seconds')->all())->toBe([180, 300, 600])
        ->and(collect($ads)->where('ad_format', 'rewarded')->first()['reward_opportunity_id'])->toStartWith('rew_');

    // Second request succeeds, third hits 429 rate limit
    $this->withToken($token)->postJson('/api/v1/ads/manifest', [
        'video_id' => 'vid_100',
        'video_duration_seconds' => 650,
    ])->assertOk();

    $this->withToken($token)->postJson('/api/v1/ads/manifest', [
        'video_id' => 'vid_100',
        'video_duration_seconds' => 650,
    ])->assertStatus(429)->assertJsonPath('error.code', 'RATE_LIMIT_EXCEEDED');
});

it('removes conflicting final mid-roll when too close to post-roll and preserves valid spacing', function (): void {
    $campaign = AdCampaign::create(['title' => 'Gap Test', 'status' => CampaignStatus::Active]);
    $midCreative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::MidRoll,
        'creative_type' => CreativeType::Video,
    ]);
    $postCreative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PostRoll,
        'creative_type' => CreativeType::Video,
    ]);

    AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $midCreative->id,
        'placement_type' => PlacementType::MidRoll,
        'trigger_at_seconds' => 0,
    ]);
    AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $postCreative->id,
        'placement_type' => PlacementType::PostRoll,
        'trigger_at_seconds' => 0,
    ]);

    AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => false,
        'postroll_enabled' => true,
        'midroll_timestamps' => [200, 550],
        'min_gap_seconds' => 120,
        'max_ads_per_video' => 5,
    ]);

    $builder = app(ManifestBuilderService::class);

    // Video 600s: 550 is 50s (< 120s) from post-roll(600) -> 550 removed, 200 & post_roll(600) preserved
    $conflictManifest = $builder->build('vid_gap_1', 600, 'usr_g1');
    $conflictAds = collect($conflictManifest['ads']);
    expect($conflictAds->where('ad_format', 'mid_roll')->pluck('trigger_at_seconds')->all())->toBe([200])
        ->and($conflictAds->where('ad_format', 'post_roll')->pluck('trigger_at_seconds')->all())->toBe([600]);

    // Video 700s: 550 is 150s (>= 120s) from post-roll(700) -> both 200, 550, and post_roll(700) preserved
    $validManifest = $builder->build('vid_gap_2', 700, 'usr_g1');
    $validAds = collect($validManifest['ads']);
    expect($validAds->where('ad_format', 'mid_roll')->pluck('trigger_at_seconds')->all())->toBe([200, 550])
        ->and($validAds->where('ad_format', 'post_roll')->pluck('trigger_at_seconds')->all())->toBe([700]);
});
