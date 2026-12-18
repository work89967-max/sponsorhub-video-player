<?php

namespace SponsorHub\VideoAds\Contracts;

use Illuminate\Http\Request;

interface SessionTokenContract
{
    /**
     * Optionally resolve a host-authenticated viewer ID from the incoming request
     * (e.g., via Sanctum or JWT), returning null for anonymous device viewers.
     */
    public function resolveViewerId(Request $request): ?string;

    /**
     * Issue a short-lived server-signed session token for the given client and viewer.
     *
     * @return array{session_token: string, token_type: string, expires_in: int, expires_at: string}
     */
    public function issueToken(string $clientId, string $viewerId, string $deviceFingerprint, ?int $ttlSeconds = null): array;

    /**
     * Verify a short-lived session token and return its decoded claims, or null if invalid/revoked.
     *
     * @return array<string, mixed>|null
     */
    public function verifyToken(string $token): ?array;
}
