<?php

use Illuminate\Support\Facades\Storage;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Models\ApiClient;
use SponsorHub\VideoAds\Services\MediaStreamService;

it('rate limits session endpoint and resets after cooldown window', function (): void {
    config()->set('video-ads.rate_limits.session', 2);

    ApiClient::create([
        'client_id' => 'rl_client',
        'name' => 'Rate Limit Test',
        'is_active' => true,
    ]);

    $payload = [
        'viewer_id' => 'usr_1',
        'device_fingerprint' => 'dev_1',
    ];
    $headers = ['X-SH-Client-Id' => 'rl_client'];

    $this->postJson('/api/v1/ads/session', $payload, $headers)
        ->assertOk()
        ->assertHeader('X-RateLimit-Limit', '2')
        ->assertHeader('X-RateLimit-Remaining', '1');

    $this->postJson('/api/v1/ads/session', $payload, $headers)
        ->assertOk()
        ->assertHeader('X-RateLimit-Remaining', '0');

    // Exceeded limit -> 429 JSON envelope
    $this->postJson('/api/v1/ads/session', $payload, $headers)
        ->assertStatus(429)
        ->assertHeader('Retry-After')
        ->assertJsonPath('success', false)
        ->assertJsonPath('error.code', 'RATE_LIMIT_EXCEEDED');

    // Travel past 60s window -> resets cleanly
    $this->travel(61)->seconds();

    $this->postJson('/api/v1/ads/session', $payload, $headers)
        ->assertOk()
        ->assertHeader('X-RateLimit-Remaining', '1');
});

it('rate limits media streaming endpoint while allowing valid signed requests within limit', function (): void {
    config()->set('video-ads.rate_limits.media', 2);

    Storage::fake('video_ads_local');
    Storage::disk('video_ads_local')->put('video/rl.webm', '0123456789');

    $campaign = AdCampaign::create(['title' => 'RL Media', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/rl.webm',
        'mime_type' => 'video/webm',
    ]);

    $signedUrl = app(MediaStreamService::class)->generateSignedUrl($creative, 'primary');

    $this->get($signedUrl)
        ->assertOk()
        ->assertHeader('X-RateLimit-Limit', '2')
        ->assertHeader('X-RateLimit-Remaining', '1');

    $this->get($signedUrl, ['Range' => 'bytes=0-4'])
        ->assertStatus(206)
        ->assertHeader('X-RateLimit-Remaining', '0');

    $this->get($signedUrl)
        ->assertStatus(429)
        ->assertJsonPath('success', false)
        ->assertJsonPath('error.code', 'RATE_LIMIT_EXCEEDED');

    $this->travel(61)->seconds();

    $this->get($signedUrl)->assertOk();
});
