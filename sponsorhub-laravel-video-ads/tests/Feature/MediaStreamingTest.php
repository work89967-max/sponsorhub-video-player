<?php

use Illuminate\Support\Facades\Storage;
use SponsorHub\VideoAds\Enums\AdFormat;
use SponsorHub\VideoAds\Enums\CampaignStatus;
use SponsorHub\VideoAds\Enums\CreativeType;
use SponsorHub\VideoAds\Models\AdCampaign;
use SponsorHub\VideoAds\Models\AdCreative;
use SponsorHub\VideoAds\Services\MediaStreamService;

it('rejects unsigned, tampered, or expired media urls', function (): void {
    Storage::fake('video_ads_local');
    Storage::disk('video_ads_local')->put('video/sample.webm', '0123456789ABCDEFGHIJ');

    $campaign = AdCampaign::create(['title' => 'Stream', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/sample.webm',
        'mime_type' => 'video/webm',
    ]);

    $this->get("/api/v1/ads/media/{$creative->uuid}")->assertStatus(403);

    $service = app(MediaStreamService::class);
    $expiredUrl = $service->generateSignedUrl($creative, 'primary', null, -60);
    $this->get($expiredUrl)->assertStatus(403);

    $validUrl = $service->generateSignedUrl($creative, 'primary');
    $this->get($validUrl.'tamper')->assertStatus(403);
});

it('rejects path traversal, absolute paths, and null bytes before accessing storage or headers', function (): void {
    Storage::fake('video_ads_local');

    $campaign = AdCampaign::create(['title' => 'Traversal', 'status' => CampaignStatus::Active]);
    $service = app(MediaStreamService::class);

    $maliciousPaths = [
        '../../.env',
        'video/../../../etc/passwd',
        '/etc/passwd',
        'C:\\Windows\\win.ini',
        "video/test.webm\0.png",
    ];

    foreach ($maliciousPaths as $badPath) {
        $creative = AdCreative::create([
            'campaign_id' => $campaign->id,
            'ad_format' => AdFormat::PreRoll,
            'creative_type' => CreativeType::Video,
            'file_path' => $badPath,
            'mime_type' => 'video/webm',
        ]);

        $url = $service->generateSignedUrl($creative, 'primary');
        $this->get($url)
            ->assertStatus(403)
            ->assertJsonPath('error.code', 'INVALID_MEDIA_PATH');
    }
});

it('streams 200, 206 partial content, and 416 range not satisfiable with etag and mime headers', function (): void {
    Storage::fake('video_ads_local');
    Storage::disk('video_ads_local')->put('video/sample.webm', '0123456789ABCDEFGHIJ'); // 20 bytes

    $campaign = AdCampaign::create(['title' => 'Stream', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::PreRoll,
        'creative_type' => CreativeType::Video,
        'file_path' => 'video/sample.webm',
        'mime_type' => 'video/webm',
    ]);

    $signedUrl = app(MediaStreamService::class)->generateSignedUrl($creative, 'primary');

    // 200 OK full response
    $full = $this->get($signedUrl);
    $full->assertOk()
        ->assertHeader('Content-Type', 'video/webm')
        ->assertHeader('Accept-Ranges', 'bytes')
        ->assertHeader('Content-Length', '20')
        ->assertHeader('X-Content-Type-Options', 'nosniff');
    expect($full->headers->get('ETag'))->not->toBeEmpty();
    expect($full->streamedContent())->toBe('0123456789ABCDEFGHIJ');

    // 206 Partial Content: bytes=0-9
    $part = $this->get($signedUrl, ['Range' => 'bytes=0-9']);
    $part->assertStatus(206)
        ->assertHeader('Content-Range', 'bytes 0-9/20')
        ->assertHeader('Content-Length', '10');
    expect($part->streamedContent())->toBe('0123456789');

    // 206 Partial Content: suffix bytes=-5
    $suffix = $this->get($signedUrl, ['Range' => 'bytes=-5']);
    $suffix->assertStatus(206)
        ->assertHeader('Content-Range', 'bytes 15-19/20')
        ->assertHeader('Content-Length', '5');
    expect($suffix->streamedContent())->toBe('FGHIJ');

    // 416 Range Not Satisfiable
    $this->get($signedUrl, ['Range' => 'bytes=999-1000'])
        ->assertStatus(416)
        ->assertHeader('Content-Range', 'bytes */20');
});

it('sets csp headers for html creatives and supports nginx/apache streaming drivers', function (): void {
    Storage::fake('video_ads_local');
    Storage::disk('video_ads_local')->put('html/banner.html', '<div>Ad</div>');

    $campaign = AdCampaign::create(['title' => 'HTML', 'status' => CampaignStatus::Active]);
    $creative = AdCreative::create([
        'campaign_id' => $campaign->id,
        'ad_format' => AdFormat::OverlayBanner,
        'creative_type' => CreativeType::Html,
        'file_path' => 'html/banner.html',
        'mime_type' => 'text/html',
    ]);

    $signedUrl = app(MediaStreamService::class)->generateSignedUrl($creative, 'primary');

    $this->get($signedUrl)
        ->assertOk()
        ->assertHeader('Content-Type', 'text/html; charset=utf-8')
        ->assertHeader('Content-Security-Policy', "default-src 'self' data: https:; object-src 'none'; frame-ancestors 'none';");

    config()->set('video-ads.storage.streaming_driver', 'nginx');
    $this->get($signedUrl)
        ->assertOk()
        ->assertHeader('X-Accel-Redirect', '/_internal_ads/html/banner.html');

    config()->set('video-ads.storage.streaming_driver', 'apache');
    $apacheRes = $this->get($signedUrl)->assertOk();
    expect($apacheRes->headers->get('X-Sendfile'))->toContain('banner.html');
});
