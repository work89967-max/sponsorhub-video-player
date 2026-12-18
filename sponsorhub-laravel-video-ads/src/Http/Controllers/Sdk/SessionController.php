<?php

namespace SponsorHub\VideoAds\Http\Controllers\Sdk;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use SponsorHub\VideoAds\Contracts\SessionTokenContract;
use SponsorHub\VideoAds\Models\ApiClient;

class SessionController extends Controller
{
    public function __construct(
        private readonly SessionTokenContract $sessionTokens,
    ) {}

    public function store(Request $request): JsonResponse
    {
        $clientId = (string) $request->header('X-SH-Client-Id', '');
        if ($clientId === '') {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'CLIENT_ID_MISSING',
                    'message' => 'X-SH-Client-Id header is required.',
                ],
            ], 401);
        }

        $client = ApiClient::active()->where('client_id', $clientId)->first();
        if ($client === null) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'CLIENT_INVALID',
                    'message' => 'Unknown or inactive API client.',
                ],
            ], 401);
        }

        $origin = $request->header('Origin');
        if ($origin !== null && ! empty($client->allowed_origins) && ! in_array($origin, $client->allowed_origins, true)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'ORIGIN_NOT_ALLOWED',
                    'message' => 'Origin is not permitted for this API client.',
                ],
            ], 403);
        }

        $bundleId = $request->header('X-SH-Bundle-Id');
        if ($bundleId !== null && ! empty($client->allowed_bundle_ids) && ! in_array($bundleId, $client->allowed_bundle_ids, true)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'BUNDLE_NOT_ALLOWED',
                    'message' => 'Application bundle ID is not permitted for this API client.',
                ],
            ], 403);
        }

        $validated = $request->validate([
            'viewer_id' => ['nullable', 'string', 'max:128'],
            'device_fingerprint' => ['required', 'string', 'max:256'],
            'platform' => ['nullable', 'string', 'in:android,ios,web'],
        ]);

        $resolvedViewerId = $this->sessionTokens->resolveViewerId($request)
            ?? ($validated['viewer_id'] ?? null);

        if (empty($resolvedViewerId)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'VIEWER_ID_REQUIRED',
                    'message' => 'A viewer_id is required when no authenticated user is present.',
                ],
            ], 422);
        }

        $tokenData = $this->sessionTokens->issueToken(
            clientId: $client->client_id,
            viewerId: $resolvedViewerId,
            deviceFingerprint: $validated['device_fingerprint'],
            ttlSeconds: $client->token_ttl_seconds,
        );

        return response()->json([
            'success' => true,
            'data' => $tokenData,
        ]);
    }
}
