<?php

use Illuminate\Support\Facades\Route;
use SponsorHub\VideoAds\Http\Middleware\VerifySessionToken;
use SponsorHub\VideoAds\Models\ApiClient;
use SponsorHub\VideoAds\Services\SessionTokenService;

it('issues a 30-minute session token for an active api client with iss and aud claims', function (): void {
    ApiClient::create([
        'client_id' => 'sh_mobile_v1',
        'name' => 'SponsorHub Mobile',
        'token_ttl_seconds' => 1800,
        'is_active' => true,
    ]);

    $response = $this->postJson('/api/v1/ads/session', [
        'viewer_id' => 'usr_101',
        'device_fingerprint' => 'device_abc',
        'platform' => 'ios',
    ], [
        'X-SH-Client-Id' => 'sh_mobile_v1',
    ]);

    $response->assertOk()
        ->assertJsonPath('success', true)
        ->assertJsonPath('data.token_type', 'Bearer')
        ->assertJsonPath('data.expires_in', 1800);

    $token = $response->json('data.session_token');
    $claims = app(SessionTokenService::class)->verifyToken($token);

    expect($claims)->not->toBeNull()
        ->and($claims['client_id'])->toBe('sh_mobile_v1')
        ->and($claims['viewer_id'])->toBe('usr_101')
        ->and($claims['iss'])->toBe('sponsorhub-video-ads')
        ->and($claims['aud'])->toBe('sponsorhub-sdk');
});

it('rejects missing, unknown, or inactive api clients and disallowed origins', function (): void {
    $this->postJson('/api/v1/ads/session', [
        'viewer_id' => 'usr_1',
        'device_fingerprint' => 'dev_1',
    ])->assertStatus(401)->assertJsonPath('error.code', 'CLIENT_ID_MISSING');

    ApiClient::create([
        'client_id' => 'inactive_app',
        'name' => 'Inactive',
        'is_active' => false,
    ]);

    $this->postJson('/api/v1/ads/session', [
        'viewer_id' => 'usr_1',
        'device_fingerprint' => 'dev_1',
    ], ['X-SH-Client-Id' => 'inactive_app'])
        ->assertStatus(401)
        ->assertJsonPath('error.code', 'CLIENT_INVALID');

    ApiClient::create([
        'client_id' => 'web_app',
        'name' => 'Web',
        'allowed_origins' => ['https://sponsorhub.example.com'],
        'is_active' => true,
    ]);

    $this->postJson('/api/v1/ads/session', [
        'viewer_id' => 'usr_1',
        'device_fingerprint' => 'dev_1',
    ], [
        'X-SH-Client-Id' => 'web_app',
        'Origin' => 'https://evil.example.com',
    ])->assertStatus(403)->assertJsonPath('error.code', 'ORIGIN_NOT_ALLOWED');
});

it('rejects expired, tampered, and revoked session tokens in middleware', function (): void {
    Route::middleware([VerifySessionToken::class])->get('/api/v1/ads/_test_protected', function () {
        return response()->json(['ok' => true]);
    });

    /** @var SessionTokenService $service */
    $service = app(SessionTokenService::class);
    $issued = $service->issueToken('sh_mobile_v1', 'usr_5', 'dev_5', 1800);
    $token = $issued['session_token'];

    $this->withToken($token)->getJson('/api/v1/ads/_test_protected')->assertOk();

    // Tampered token
    $this->withToken($token.'tamper')->getJson('/api/v1/ads/_test_protected')->assertStatus(401);

    // Revoked token
    $claims = $service->verifyToken($token);
    $service->revokeToken($claims['jti'], $claims['exp']);
    $this->withToken($token)->getJson('/api/v1/ads/_test_protected')->assertStatus(401);

    // Expired token
    $expired = $service->issueToken('sh_mobile_v1', 'usr_5', 'dev_5', -10);
    $this->withToken($expired['session_token'])->getJson('/api/v1/ads/_test_protected')->assertStatus(401);
});

it('rejects jwt tokens with invalid alg/typ headers or issuer/audience mismatch', function (): void {
    /** @var SessionTokenService $service */
    $service = app(SessionTokenService::class);
    $secret = (string) config('video-ads.security.server_secret');

    $b64 = static fn (array $data): string => rtrim(strtr(base64_encode(json_encode($data, JSON_THROW_ON_ERROR)), '+/', '-_'), '=');
    $sign = static fn (string $h, string $p) => rtrim(strtr(base64_encode(hash_hmac('sha256', "{$h}.{$p}", $secret, true)), '+/', '-_'), '=');

    $validPayload = [
        'iss' => 'sponsorhub-video-ads',
        'aud' => 'sponsorhub-sdk',
        'jti' => 'jti_1',
        'client_id' => 'sh_mobile_v1',
        'viewer_id' => 'usr_1',
        'iat' => now()->timestamp,
        'exp' => now()->timestamp + 600,
    ];

    // Invalid alg=none
    $h1 = $b64(['alg' => 'none', 'typ' => 'JWT']);
    $p1 = $b64($validPayload);
    expect($service->verifyToken("{$h1}.{$p1}.".$sign($h1, $p1)))->toBeNull();

    // Invalid typ
    $h2 = $b64(['alg' => 'HS256', 'typ' => 'OTHER']);
    expect($service->verifyToken("{$h2}.{$p1}.".$sign($h2, $p1)))->toBeNull();

    // Issuer mismatch
    $hValid = $b64(['alg' => 'HS256', 'typ' => 'JWT']);
    $pWrongIss = $b64(array_merge($validPayload, ['iss' => 'other-service']));
    expect($service->verifyToken("{$hValid}.{$pWrongIss}.".$sign($hValid, $pWrongIss)))->toBeNull();

    // Audience mismatch
    $pWrongAud = $b64(array_merge($validPayload, ['aud' => 'other-app']));
    expect($service->verifyToken("{$hValid}.{$pWrongAud}.".$sign($hValid, $pWrongAud)))->toBeNull();
});
