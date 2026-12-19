<?php

use Illuminate\Support\Facades\Storage;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Enums\PlacementType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\AdPlacement;
use SponsorHub\VideoAds\Models\AdPolicy;
use SponsorHub\VideoAds\Models\ApiClient;
use SponsorHub\VideoAds\Services\MediaStreamService;

it('issues signed vertical and bottom media urls for dual-creative l_shape ads and streams both securely', function () {
    Storage::fake('video_ads_local');
    Storage::disk('video_ads_local')->put('image/l-vertical.png', 'PNG_VERTICAL_BYTES_1234567890');
    Storage::disk('video_ads_local')->put('image/l-bottom.png', 'PNG_BOTTOM_BYTES_0987654321');

    ApiClient::create([
        'client_id' => 'sh_lshape_test',
        'name' => 'LShape Test Client',
        'is_active' => true,
        'token_ttl_seconds' => 1800,
    ]);

    AdPolicy::create([
        'scope_key' => 'global',
        'preroll_enabled' => false,
        'postroll_enabled' => false,
        'max_ads_per_video' => 5,
    ]);

    $campaign = AdCampaign::create([
        'title' => 'LShape Dual Creative Campaign',
        'status' => CampaignStatus::Active,
        'priority' => 100,
        'total_budget_impressions' => 1000,
    ]);

    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::LShape,
        'creative_type' => CreativeType::Image,
        'file_path' => 'image/l-vertical.png',
        'mime_type' => 'image/png',
        'duration_seconds' => 15,
        'click_url' => 'https://example.com/lshape',
        'metadata' => [
            'side' => 'left',
            'side_bar_width_ratio' => 0.22,
            'bottom_bar_height_ratio' => 0.18,
            'allow_close' => true,
            'bottom_file_path' => 'image/l-bottom.png',
            'bottom_mime_type' => 'image/png',
        ],
        'is_active' => true,
    ]);

    AdPlacement::create([
        'campaign_id' => $campaign->id,
        'creative_id' => $creative->id,
        'placement_type' => PlacementType::Overlay,
        'trigger_at_seconds' => 5,
    ]);

    $session = $this->postJson('/api/v1/ads/session', [
        'viewer_id' => 'viewer_lshape_1',
        'device_fingerprint' => 'fp_lshape_1',
        'platform' => 'web',
    ], ['X-SH-Client-Id' => 'sh_lshape_test'])->assertOk();

    $token = $session->json('data.session_token');

    $manifest = $this->postJson('/api/v1/ads/manifest', [
        'video_id' => 'vid_lshape_1',
        'video_duration_seconds' => 120,
        'platform' => 'web',
        'engine' => 'video_player',
    ], ['Authorization' => "Bearer {$token}"])->assertOk();

    $ad = collect($manifest->json('data.ads'))->firstWhere('ad_format', 'l_shape');
    expect($ad)->not->toBeNull();
    expect($ad['media_url'])->toContain('variant=primary');
    expect($ad['bottom_media_url'])->toContain('variant=bottom');
    expect($ad['metadata']['bottom_media_url'])->toBe($ad['bottom_media_url']);
    expect($ad['metadata'])->not->toHaveKey('bottom_file_path');

    // Stream both vertical and bottom signed media URLs
    $this->get($ad['media_url'])
        ->assertOk()
        ->assertHeader('Content-Type', 'image/png');

    $this->get($ad['bottom_media_url'])
        ->assertOk()
        ->assertHeader('Content-Type', 'image/png');

    // Reject tampered signature on bottom variant
    $this->get($ad['bottom_media_url'].'tampered')
        ->assertStatus(403);
});

it('blocks path traversal in l_shape bottom_file_path', function () {
    Storage::fake('video_ads_local');

    $campaign = AdCampaign::create([
        'title' => 'LShape Traversal Campaign',
        'status' => CampaignStatus::Active,
        'priority' => 50,
    ]);

    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::LShape,
        'creative_type' => CreativeType::Image,
        'file_path' => 'image/ok.png',
        'mime_type' => 'image/png',
        'metadata' => [
            'bottom_file_path' => '../.env',
            'bottom_mime_type' => 'image/png',
        ],
        'is_active' => true,
    ]);

    $stream = app(MediaStreamService::class);
    $url = $stream->generateSignedUrl($creative, 'bottom', 'viewer_sec');

    $this->get($url)
        ->assertStatus(403)
        ->assertJsonPath('error.code', 'INVALID_MEDIA_PATH');
});
