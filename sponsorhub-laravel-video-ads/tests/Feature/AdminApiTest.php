<?php

use Illuminate\Foundation\Auth\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;
use SponsorHub\VideoAds\Enums\EventType;
use SponsorHub\VideoAds\Models\AdTrackingEvent;
use SponsorHub\VideoAds\Models\ApiClient;

it('blocks unauthenticated and unauthorized users from admin endpoints', function (): void {
    $this->getJson('/api/v1/ads/admin/campaigns')->assertStatus(401);

    $user = new User;
    $user->id = 1;

    // Default AdAuthorizationContract is fail-closed
    $this->actingAs($user)
        ->getJson('/api/v1/ads/admin/campaigns')
        ->assertStatus(403);
});

it('allows authorized host admin to manage campaigns, creatives, policies, and placements', function (): void {
    Storage::fake('video_ads_local');

    app()->singleton(AdAuthorizationContract::class, fn () => new class implements AdAuthorizationContract
    {
        public function canManageAds(mixed $user): bool
        {
            return true;
        }
    });

    $admin = new User;
    $admin->id = 1;

    // 1. Create Campaign
    $campaignRes = $this->actingAs($admin)->postJson('/api/v1/ads/admin/campaigns', [
        'title' => 'Q4 Sponsor',
        'status' => 'active',
        'priority' => 50,
        'total_budget_impressions' => 5000,
    ])->assertStatus(201);

    $campaignUuid = $campaignRes->json('data.uuid');

    // 2. Reject invalid magic-byte file disguised as .webm
    $fakeExecutable = UploadedFile::fake()->createWithContent('malware.webm', "MZ\x90\x00\x03\x00\x00\x00");
    $this->actingAs($admin)->post('/api/v1/ads/admin/creatives', [
        'campaign_uuid' => $campaignUuid,
        'ad_format' => 'pre_roll',
        'creative_type' => 'video',
        'file' => $fakeExecutable,
    ], ['Accept' => 'application/json'])->assertStatus(422)->assertJsonPath('error.code', 'INVALID_CREATIVE_FILE');

    // 3. Reject oversized inline html_content (> 1 MB)
    $this->actingAs($admin)->postJson('/api/v1/ads/admin/creatives', [
        'campaign_uuid' => $campaignUuid,
        'ad_format' => 'overlay_banner',
        'creative_type' => 'html',
        'html_content' => str_repeat('a', 1048577),
    ])->assertStatus(422)->assertJsonValidationErrors(['html_content']);

    // 4. Upload valid PNG creative
    $png = UploadedFile::fake()->image('banner.png', 300, 100);
    $creativeRes = $this->actingAs($admin)->post('/api/v1/ads/admin/creatives', [
        'campaign_uuid' => $campaignUuid,
        'ad_format' => 'overlay_banner',
        'creative_type' => 'image',
        'file' => $png,
        'duration_seconds' => 15,
    ], ['Accept' => 'application/json'])->assertStatus(201);

    $creativeUuid = $creativeRes->json('data.uuid');
    $creativeId = $creativeRes->json('data.id');
    expect($creativeRes->json('data.mime_type'))->toBe('image/png');

    // 5. Reject ambiguous policy scope (both campaign_uuid and target_video_id)
    $this->actingAs($admin)->putJson('/api/v1/ads/admin/policies', [
        'campaign_uuid' => $campaignUuid,
        'target_video_id' => 'vid_123',
        'preroll_enabled' => true,
    ])->assertStatus(422)->assertJsonPath('error.code', 'AMBIGUOUS_POLICY_SCOPE');

    // 6. Upsert Global, Campaign, and Video Policies
    $this->actingAs($admin)->putJson('/api/v1/ads/admin/policies', [
        'preroll_enabled' => true,
        'max_ads_per_video' => 4,
    ])->assertOk()->assertJsonPath('data.scope_key', 'global');

    $this->actingAs($admin)->putJson('/api/v1/ads/admin/policies', [
        'campaign_uuid' => $campaignUuid,
        'max_ads_per_video' => 2,
    ])->assertOk()->assertJsonPath('data.scope_key', 'campaign:'.$campaignRes->json('data.id'));

    $this->actingAs($admin)->putJson('/api/v1/ads/admin/policies', [
        'target_video_id' => 'vid_123',
        'max_ads_per_video' => 1,
    ])->assertOk()->assertJsonPath('data.scope_key', 'video:vid_123');

    // 7. Create Placement
    $placementRes = $this->actingAs($admin)->postJson('/api/v1/ads/admin/placements', [
        'campaign_uuid' => $campaignUuid,
        'creative_uuid' => $creativeUuid,
        'placement_type' => 'overlay',
        'trigger_at_seconds' => 45,
    ])->assertStatus(201)->assertJsonPath('data.trigger_at_seconds', 45);

    $placementId = $placementRes->json('data.id');

    // 8. Return 409 ASSET_IN_USE when deleting creative or placement with tracking events
    $client = ApiClient::create(['client_id' => 'test_app', 'name' => 'Test']);
    AdTrackingEvent::create([
        'event_uuid' => (string) Str::uuid(),
        'manifest_id' => 'man_99',
        'placement_id' => $placementId,
        'campaign_id' => $campaignRes->json('data.id'),
        'creative_id' => $creativeId,
        'api_client_id' => $client->id,
        'viewer_id' => 'usr_99',
        'video_id' => 'vid_123',
        'event_type' => EventType::Impression,
    ]);

    $this->actingAs($admin)
        ->deleteJson("/api/v1/ads/admin/placements/{$placementId}")
        ->assertStatus(409)
        ->assertJsonPath('error.code', 'ASSET_IN_USE');

    $this->actingAs($admin)
        ->deleteJson("/api/v1/ads/admin/creatives/{$creativeUuid}")
        ->assertStatus(409)
        ->assertJsonPath('error.code', 'ASSET_IN_USE');
});

it('allows external api access with X-API-Key and supports external media urls for all ad formats', function (): void {
    config()->set('video-ads.security.admin_api_key', 'swift_secret_api_key_123');

    // Invalid key is rejected
    $this->withHeader('X-API-Key', 'wrong_key')
        ->getJson('/api/v1/ads/admin/campaigns')
        ->assertStatus(401);

    // Valid key creates campaign without user session
    $campaignRes = $this->withHeader('X-API-Key', 'swift_secret_api_key_123')
        ->postJson('/api/v1/ads/admin/campaigns', [
            'title' => 'External API Campaign',
            'status' => 'active',
            'priority' => 20,
        ])->assertStatus(201);

    $campaignUuid = $campaignRes->json('data.uuid');

    // Create L-Shape ad via external URLs (no file upload required)
    $lShapeRes = $this->withHeader('X-API-Key', 'swift_secret_api_key_123')
        ->postJson('/api/v1/ads/admin/creatives', [
            'campaign_uuid' => $campaignUuid,
            'ad_format' => 'l_shape',
            'creative_type' => 'image',
            'media_url' => 'https://cdn.example.com/ads/lshape-vertical.png',
            'bottom_media_url' => 'https://cdn.example.com/ads/lshape-bottom.png',
            'click_url' => 'https://example.com/offer',
            'duration_seconds' => 15,
        ])->assertStatus(201);

    $lShapeUuid = $lShapeRes->json('data.uuid');

    // Create Pre-Roll video ad via external URL + fallback URL
    $preRollRes = $this->withHeader('X-API-Key', 'swift_secret_api_key_123')
        ->postJson('/api/v1/ads/admin/creatives', [
            'campaign_uuid' => $campaignUuid,
            'ad_format' => 'pre_roll',
            'creative_type' => 'video',
            'media_url' => 'https://cdn.example.com/ads/preroll.webm',
            'fallback_media_url' => 'https://cdn.example.com/ads/preroll.mp4',
            'duration_seconds' => 10,
        ])->assertStatus(201);

    $preRollUuid = $preRollRes->json('data.uuid');

    $this->withHeader('X-API-Key', 'swift_secret_api_key_123')
        ->postJson('/api/v1/ads/admin/placements', [
            'campaign_uuid' => $campaignUuid,
            'creative_uuid' => $lShapeUuid,
            'placement_type' => 'overlay',
            'trigger_at_seconds' => 5,
        ])->assertStatus(201);

    $this->withHeader('X-API-Key', 'swift_secret_api_key_123')
        ->postJson('/api/v1/ads/admin/placements', [
            'campaign_uuid' => $campaignUuid,
            'creative_uuid' => $preRollUuid,
            'placement_type' => 'pre_roll',
            'trigger_at_seconds' => 0,
        ])->assertStatus(201);

    // Manifest returns external URLs properly
    $manifest = app(\SponsorHub\VideoAds\Services\ManifestBuilderService::class)->build(
        videoId: 'ext_vid_1',
        videoDurationSeconds: 120,
        viewerId: 'viewer_1',
    );

    $preRollAd = collect($manifest['ads'])->firstWhere('ad_format', 'pre_roll');
    $lShapeAd = collect($manifest['ads'])->firstWhere('ad_format', 'l_shape');

    expect($preRollAd['media_url'])->toBe('https://cdn.example.com/ads/preroll.webm')
        ->and($preRollAd['fallback_media_url'])->toBe('https://cdn.example.com/ads/preroll.mp4')
        ->and($lShapeAd['media_url'])->toBe('https://cdn.example.com/ads/lshape-vertical.png')
        ->and($lShapeAd['bottom_media_url'])->toBe('https://cdn.example.com/ads/lshape-bottom.png')
        ->and($lShapeAd['metadata']['bottom_media_url'])->toBe('https://cdn.example.com/ads/lshape-bottom.png');
});
