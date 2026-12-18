<?php

namespace SponsorHub\VideoAds\Http\Controllers\Sdk;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use SponsorHub\VideoAds\Services\ManifestBuilderService;

class ManifestController extends Controller
{
    public function __construct(
        private readonly ManifestBuilderService $manifests,
    ) {}

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'video_id' => ['required', 'string', 'max:120'],
            'video_duration_seconds' => ['required', 'integer', 'min:1', 'max:86400'],
            'platform' => ['nullable', 'string', 'in:android,ios,web'],
            'engine' => ['nullable', 'string', 'in:media_kit,video_player'],
            'supported_codecs' => ['nullable', 'array'],
            'supported_codecs.*' => ['string', 'max:32'],
        ]);

        /** @var array<string, mixed> $session */
        $session = $request->attributes->get('video_ads_session', []);

        $manifest = $this->manifests->build(
            videoId: $validated['video_id'],
            videoDurationSeconds: (int) $validated['video_duration_seconds'],
            viewerId: (string) $session['viewer_id'],
            platform: $validated['platform'] ?? 'android',
            engine: $validated['engine'] ?? 'media_kit',
            supportedCodecs: $validated['supported_codecs'] ?? [],
        );

        return response()->json([
            'success' => true,
            'data' => $manifest,
        ]);
    }
}
