<?php

namespace SponsorHub\VideoAds\Http\Middleware;

use Closure;
use Illuminate\Cache\RateLimiter;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class RateLimitSdkRequests
{
    public function __construct(
        private readonly RateLimiter $limiter,
    ) {}

    public function handle(Request $request, Closure $next, string $bucket = 'session'): Response
    {
        $maxAttempts = max(1, (int) config("video-ads.rate_limits.{$bucket}", 60));
        $decaySeconds = 60;
        $key = $this->resolveKey($request, $bucket);

        if ($this->limiter->tooManyAttempts($key, $maxAttempts)) {
            $retryAfter = max(1, $this->limiter->availableIn($key));

            return response()->json([
                'success' => false,
                'error' => [
                    'code' => 'RATE_LIMIT_EXCEEDED',
                    'message' => 'Too many requests. Please retry after the cooldown window.',
                    'details' => [
                        'retry_after_seconds' => $retryAfter,
                    ],
                ],
            ], 429, [
                'Retry-After' => (string) $retryAfter,
                'X-RateLimit-Limit' => (string) $maxAttempts,
                'X-RateLimit-Remaining' => '0',
            ]);
        }

        $this->limiter->hit($key, $decaySeconds);
        $remaining = max(0, $this->limiter->remaining($key, $maxAttempts));

        $response = $next($request);

        $response->headers->set('X-RateLimit-Limit', (string) $maxAttempts);
        $response->headers->set('X-RateLimit-Remaining', (string) $remaining);

        return $response;
    }

    private function resolveKey(Request $request, string $bucket): string
    {
        $ip = (string) ($request->ip() ?? '0.0.0.0');

        if ($bucket === 'session') {
            $clientId = (string) $request->header('X-SH-Client-Id', 'anonymous');

            return 'video_ads:rl:session:'.sha1("{$ip}|{$clientId}");
        }

        if ($bucket === 'media') {
            $creativeUuid = (string) $request->route('creative_uuid', 'all');

            return 'video_ads:rl:media:'.sha1("{$ip}|{$creativeUuid}");
        }

        return 'video_ads:rl:'.$bucket.':'.sha1($ip);
    }
}
