<?php

namespace SponsorHub\VideoAds\Http\Controllers\Sdk;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Validation\Rule;
use SponsorHub\VideoAds\Enums\EventType;
use SponsorHub\VideoAds\Services\TrackingService;

class TrackingController extends Controller
{
    public function __construct(
        private readonly TrackingService $tracking,
    ) {}

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'manifest_token' => ['required', 'string'],
            'events' => ['required', 'array', 'min:1', 'max:50'],
            'events.*.event_uuid' => ['required', 'uuid'],
            'events.*.slot_id' => ['required', 'string', 'max:64'],
            'events.*.placement_id' => ['required', 'integer', 'min:1'],
            'events.*.campaign_uuid' => ['required', 'uuid'],
            'events.*.creative_uuid' => ['required', 'uuid'],
            'events.*.video_id' => ['required', 'string', 'max:120'],
            'events.*.event_type' => ['required', Rule::enum(EventType::class)],
            'events.*.playback_position_seconds' => ['sometimes', 'integer', 'min:0'],
            'events.*.reward_opportunity_id' => ['nullable', 'string', 'max:64'],
            'events.*.occurred_at' => ['nullable', 'date'],
            'events.*.metadata' => ['nullable', 'array'],
        ]);

        /** @var array<string, mixed> $session */
        $session = $request->attributes->get('video_ads_session', []);

        $result = $this->tracking->processBatch(
            manifestToken: $validated['manifest_token'],
            events: $validated['events'],
            sessionClaims: $session,
            ipAddress: $request->ip(),
            userAgent: $request->userAgent(),
        );

        return response()->json([
            'success' => true,
            'data' => $result,
        ]);
    }
}
