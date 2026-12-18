<?php

namespace SponsorHub\VideoAds\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use SponsorHub\VideoAds\Contracts\SessionTokenContract;
use Symfony\Component\HttpFoundation\Response;

class VerifySessionToken
{
    public function __construct(
        private readonly SessionTokenContract $sessionTokens,
    ) {}

    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->bearerToken();
        if (empty($token)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'SESSION_TOKEN_MISSING',
                    'message' => 'A valid Bearer session token is required.',
                ],
            ], 401);
        }

        $claims = $this->sessionTokens->verifyToken($token);
        if ($claims === null) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'SESSION_TOKEN_INVALID',
                    'message' => 'Session token is invalid, expired, or revoked.',
                ],
            ], 401);
        }

        $request->attributes->set('video_ads_session', $claims);

        return $next($request);
    }
}
