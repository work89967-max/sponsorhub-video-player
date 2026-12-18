<?php

namespace SponsorHub\VideoAds\Services;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Str;
use RuntimeException;
use SponsorHub\VideoAds\Contracts\SessionTokenContract;

class SessionTokenService implements SessionTokenContract
{
    private const REVOKED_CACHE_PREFIX = 'video_ads:revoked:';

    public function resolveViewerId(Request $request): ?string
    {
        $user = $request->user();

        if ($user !== null && method_exists($user, 'getAuthIdentifier')) {
            return (string) $user->getAuthIdentifier();
        }

        return null;
    }

    public function issueToken(
        string $clientId,
        string $viewerId,
        string $deviceFingerprint,
        ?int $ttlSeconds = null,
    ): array {
        $ttl = $ttlSeconds ?? (int) config('video-ads.security.session_ttl_seconds', 1800);
        $now = now()->timestamp;
        $exp = $now + $ttl;

        $header = $this->base64UrlEncode(json_encode([
            'alg' => 'HS256',
            'typ' => 'JWT',
        ], JSON_THROW_ON_ERROR));

        $payload = $this->base64UrlEncode(json_encode([
            'iss' => (string) config('video-ads.security.issuer', 'sponsorhub-video-ads'),
            'aud' => (string) config('video-ads.security.audience', 'sponsorhub-sdk'),
            'jti' => (string) Str::uuid(),
            'client_id' => $clientId,
            'viewer_id' => $viewerId,
            'device_hash' => hash('sha256', $deviceFingerprint),
            'iat' => $now,
            'exp' => $exp,
        ], JSON_THROW_ON_ERROR));

        $signature = $this->sign("{$header}.{$payload}");

        return [
            'session_token' => "{$header}.{$payload}.{$signature}",
            'token_type' => 'Bearer',
            'expires_in' => $ttl,
            'expires_at' => now()->setTimestamp($exp)->toIso8601ZuluString(),
        ];
    }

    public function verifyToken(string $token): ?array
    {
        $parts = explode('.', $token);
        if (count($parts) !== 3) {
            return null;
        }

        [$header, $payload, $signature] = $parts;

        $headerData = json_decode($this->base64UrlDecode($header), true);
        if (! is_array($headerData)
            || ($headerData['alg'] ?? null) !== 'HS256'
            || ($headerData['typ'] ?? null) !== 'JWT') {
            return null;
        }

        $expectedSignature = $this->sign("{$header}.{$payload}");
        if (! hash_equals($expectedSignature, $signature)) {
            return null;
        }

        $decoded = json_decode($this->base64UrlDecode($payload), true);
        if (! is_array($decoded)) {
            return null;
        }

        $expectedIssuer = (string) config('video-ads.security.issuer', 'sponsorhub-video-ads');
        $expectedAudience = (string) config('video-ads.security.audience', 'sponsorhub-sdk');

        if (($decoded['iss'] ?? null) !== $expectedIssuer
            || ($decoded['aud'] ?? null) !== $expectedAudience) {
            return null;
        }

        $now = now()->timestamp;
        if (! isset($decoded['exp'], $decoded['jti'], $decoded['viewer_id'], $decoded['client_id'])) {
            return null;
        }

        if ((int) $decoded['exp'] <= $now) {
            return null;
        }

        if ($this->isRevoked((string) $decoded['jti'])) {
            return null;
        }

        return $decoded;
    }

    public function revokeToken(string $jti, int $expiresAtTimestamp): void
    {
        $ttl = max(1, $expiresAtTimestamp - now()->timestamp);
        Cache::put(self::REVOKED_CACHE_PREFIX.$jti, true, $ttl);
    }

    public function isRevoked(string $jti): bool
    {
        return (bool) Cache::get(self::REVOKED_CACHE_PREFIX.$jti, false);
    }

    private function sign(string $data): string
    {
        $secret = (string) config('video-ads.security.server_secret');
        if ($secret === '') {
            throw new RuntimeException('VIDEO_ADS_SERVER_SECRET (or APP_KEY) must be configured.');
        }

        return $this->base64UrlEncode(hash_hmac('sha256', $data, $secret, true));
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private function base64UrlDecode(string $data): string
    {
        $padded = str_pad(strtr($data, '-_', '+/'), strlen($data) % 4 === 0 ? strlen($data) : strlen($data) + 4 - (strlen($data) % 4), '=');

        return (string) base64_decode($padded, true);
    }
}
