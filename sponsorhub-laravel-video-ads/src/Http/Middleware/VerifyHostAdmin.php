<?php

namespace SponsorHub\VideoAds\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use SponsorHub\VideoAds\Contracts\AdAuthorizationContract;
use Symfony\Component\HttpFoundation\Response;

class VerifyHostAdmin
{
    public function __construct(
        private readonly AdAuthorizationContract $authorization,
    ) {}

    public function handle(Request $request, Closure $next): Response
    {
        $configuredApiKey = (string) config('video-ads.security.admin_api_key', '');
        $providedApiKey = (string) $request->header('X-API-Key', '');
        if ($configuredApiKey !== '' && $providedApiKey !== '' && hash_equals($configuredApiKey, $providedApiKey)) {
            return $next($request);
        }

        $user = $request->user();
        if ($user === null) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'UNAUTHENTICATED',
                    'message' => 'Authentication is required to manage video advertisements.',
                ],
            ], 401);
        }

        if (! $this->authorization->canManageAds($user)) {
            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'FORBIDDEN',
                    'message' => 'You are not authorized to manage video advertisements.',
                ],
            ], 403);
        }

        return $next($request);
    }
}
